# frozen_string_literal: true

require "rails_helper"

# NUTRI-058 audit: idempotency, races, retries and quota boundaries of the
# item image services that the per-service specs do not pin down.
RSpec.describe "Item image edge cases" do
  include ActiveJob::TestHelper

  let(:organization) { create(:organization) }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let!(:style) { create(:image_style, :active, organization: organization) }
  let(:recipe) { create(:recipe, :private_item, organization: organization) }

  describe "running a generation twice" do
    it "records one cost and one draft when a duplicate job runs after success" do
      generation = create(:image_generation, :item, image_style: style, sample: recipe, estimated_cost_usd: "0.03")

      Images::RunGeneration.call(generation)
      Images::RunGeneration.call(ImageGeneration.find(generation.id))
      ImageItemJob.perform_now(generation.id)

      expect(AiUsage.where(image_generation_id: generation.id).count).to eq(1)
      expect(generation.reload).to have_attributes(status: "succeeded", review_status: "pending", attempts: 0)
    end

    it "does nothing, and records no cost, when the sweep already failed it" do
      generation = create(:image_generation, :item, image_style: style, sample: recipe, created_at: 2.hours.ago)
      AiGenerationSweepJob.perform_now

      expect { ImageItemJob.perform_now(generation.id) }.not_to have_enqueued_job(ImageItemJob)

      expect(generation.reload).to have_attributes(status: "failed", error_code: "timed_out", review_status: nil)
      expect(generation.image).not_to be_attached
      expect(AiUsage.count).to eq(0)
    end

    it "does not enqueue another job when a duplicate finds a retried generation running" do
      generation = create(:image_generation, :item, image_style: style, sample: recipe, attempts: 1, status: "running",
                                                    started_at: Time.current)

      expect { ImageItemJob.perform_now(generation.id) }.not_to have_enqueued_job(ImageItemJob)
      expect(generation.reload.status).to eq("running")
    end

    it "fails without a draft or a cost when storing the image breaks" do
      generation = create(:image_generation, :item, image_style: style, sample: recipe)
      allow_any_instance_of(ActiveStorage::Attached::One).to receive(:attach).and_raise(StandardError, "disk full") # rubocop:disable RSpec/AnyInstance

      Images::RunGeneration.call(generation)

      expect(generation.reload).to have_attributes(status: "failed", error_code: "provider_error", review_status: nil)
      expect(AiUsage.count).to eq(0)
    end

    it "never records a cost for a generation that failed after its retries" do
      failing = instance_double(Images::FalProvider)
      allow(failing).to receive(:generate).and_raise(Images::ProviderError, "500")
      generation = create(:image_generation, :item, image_style: style, sample: recipe)

      3.times { Images::RunGeneration.call(generation.reload, provider: failing) }

      expect(generation.reload).to have_attributes(status: "failed", attempts: 2)
      expect(AiUsage.count).to eq(0)
      expect(Images::Quota.new(organization).used).to eq(0)
    end
  end

  describe "reviewing" do
    let!(:draft) { create(:image_generation, :pending_draft, image_style: style, sample: recipe) }
    let!(:newer) { create(:image_generation, :pending_draft, image_style: style, sample: recipe) }

    it "refuses a stale approval of a draft discarded meanwhile, leaving the item alone" do
      stale = ImageGeneration.find(draft.id)
      Images::Discard.call(generation: draft, actor: owner)

      result = Images::Approve.call(generation: stale, actor: owner)

      expect(result.error).to eq(:not_reviewable)
      expect(recipe.reload).to have_attributes(image_url: nil, image_origin: nil)
      expect(draft.reload.review_status).to eq("discarded")
    end

    it "refuses discarding a draft that was approved meanwhile and keeps the new image" do
      stale = ImageGeneration.find(draft.id)
      Images::Approve.call(generation: draft, actor: owner)

      result = Images::Discard.call(generation: stale, actor: owner)

      expect(result.error).to eq(:not_reviewable)
      expect(draft.reload.review_status).to eq("approved")
      expect(recipe.reload.image_origin).to eq("ai")
    end

    it "lets only the first of two competing approvals win" do
      first = ImageGeneration.find(draft.id)
      second = ImageGeneration.find(newer.id)

      expect(Images::Approve.call(generation: first, actor: owner)).to be_success
      expect(Images::Approve.call(generation: second, actor: owner).error).to eq(:not_reviewable)

      expect(recipe.reload.image_url).to end_with(draft.image.filename.to_s)
      expect(newer.reload.review_status).to eq("discarded")
      expect(ImageGeneration.where(sample: recipe, review_status: "approved").count).to eq(1)
    end

    it "does not approve a draft whose file is gone" do
      draft.image.detach

      expect(Images::Approve.call(generation: draft.reload, actor: owner).error).to eq(:not_reviewable)
      expect(recipe.reload.image_url).to be_nil
    end

    it "keeps the previous approved image's file after a later approval" do
      Images::Approve.call(generation: draft, actor: owner)
      first_url = recipe.reload.image_url
      Images::Discard.call(generation: newer, actor: owner)
      again = create(:image_generation, :pending_draft, image_style: style, sample: recipe)

      Images::Approve.call(generation: again, actor: owner)

      expect(recipe.reload.image_url).not_to eq(first_url)
      expect(draft.reload.image).to be_attached
      expect(draft.review_status).to eq("approved")
    end
  end

  describe "starting" do
    it "refuses a second click while the first is in flight and queues one job" do
      expect do
        2.times { Images::StartItem.call(item: recipe, actor: owner) }
      end.to have_enqueued_job(ImageItemJob).exactly(:once)
      expect(ImageGeneration.for_item(recipe).count).to eq(1)
    end

    it "allows an image when exactly the remaining budget covers its cost, and not one cent less" do
      allow(Rails.env).to receive(:test?).and_return(false)
      priced = create(:image_style, organization: organization, provider: "fal", model: "fal-ai/flux/dev")
      env = { "FAL_KEY" => "key" }
      cost = Images::Quota.unit_cost(priced, env: env)
      expect(cost).to be_positive
      organization.update!(image_monthly_budget_usd: cost)

      expect(Images::StartItem.call(item: recipe, actor: owner, style: priced, env: env)).to be_success

      other = create(:recipe, :private_item, organization: organization)
      result = Images::StartItem.call(item: other, actor: owner, style: priced, env: env)
      expect(result.error).to eq(:quota_exceeded)
    end
  end

  describe "batching" do
    def batch(**options)
      Images::StartBatch.call(organization: organization, kind: "recipe", actor: owner, **options)
    end

    it "queues nothing on a double click" do
      create_list(:recipe, 3, :private_item, organization: organization)

      first = batch
      second = batch

      expect(first.queued).to eq(3)
      expect(second).to have_attributes(queued: 0, skipped_busy: 0, skipped_quota: 0, error: nil)
      expect(ImageGeneration.count).to eq(3)
    end

    it "takes the rest on a second run when the first was capped" do
      create_list(:recipe, Images::StartBatch::CAP + 5, :private_item, organization: organization)

      first = batch
      second = batch

      expect(first).to have_attributes(queued: Images::StartBatch::CAP, capped: 5)
      expect(second).to have_attributes(queued: 5, capped: 0)
      expect(ImageGeneration.distinct.count(:sample_id)).to eq(Images::StartBatch::CAP + 5)
    end

    it "ignores ids of another organization's and global items" do
      foreign = create(:recipe, :private_item, organization: create(:organization))
      global = create(:recipe)
      own = create(:recipe, :private_item, organization: organization)

      result = batch(ids: [ foreign.id, global.id, own.id ])

      expect(result.queued).to eq(1)
      expect(ImageGeneration.pluck(:sample_id)).to eq([ own.id ])
    end

    it "leaves items with a pending draft or a running generation out" do
      drafted = create(:recipe, :private_item, organization: organization)
      create(:image_generation, :pending_draft, image_style: style, sample: drafted)

      expect(batch.queued).to eq(0)
    end
  end
end
