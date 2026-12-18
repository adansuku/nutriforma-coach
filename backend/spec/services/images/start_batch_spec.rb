# frozen_string_literal: true

require "rails_helper"

RSpec.describe Images::StartBatch do
  include ActiveJob::TestHelper

  let(:organization) { create(:organization) }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let!(:style) { create(:image_style, :active, organization: organization, provider: "fake", model: "fake-v1") }

  def recipes(count, **attributes)
    create_list(:recipe, count, :private_item, organization: organization, **attributes)
  end

  def batch(actor: owner, kind: "recipe", **options)
    described_class.call(organization: organization, kind: kind, actor: actor, **options)
  end

  it "runs 10 recipes with the fake provider into 10 pending drafts and leaves the items untouched" do
    items = recipes(10)

    result = batch
    expect(result).to be_success
    expect(result).to have_attributes(queued: 10, skipped_quota: 0, skipped_busy: 0, capped: 0)
    expect(result.batch_id).to be_present
    expect(ImageGeneration.where(batch_id: result.batch_id).count).to eq(10)

    perform_enqueued_jobs(only: ImageItemJob)

    drafts = ImageGeneration.pending_review
    expect(drafts.count).to eq(10)
    expect(drafts.map(&:status).uniq).to eq(%w[succeeded])
    expect(drafts.map { |draft| draft.image.attached? }.uniq).to eq([ true ])
    expect(drafts.map(&:sample_id)).to match_array(items.map(&:id))
    items.each { |item| expect(item.reload).to have_attributes(image_url: nil, image_origin: nil, image_credit: nil) }
  end

  it "only takes the organization's own items without an image, not busy" do
    plain = recipes(1).first
    recipes(1, image_url: "https://cdn.test/a.jpg", image_origin: "own")
    recipes(1, image_url: "", image_origin: "own")
    queued = recipes(1).first
    drafted = recipes(1).first
    create(:image_generation, :item, image_style: style, sample: queued)
    create(:image_generation, :pending_draft, image_style: style, sample: drafted)
    create(:recipe) # global
    create(:recipe, :private_item) # another organization

    result = batch

    expect(result.queued).to eq(2)
    expect(result.generations.map(&:sample_id)).to include(plain.id)
    expect(result.generations.map(&:sample_id)).not_to include(queued.id, drafted.id)
  end

  it "restricts to a scope and to ids" do
    keep, other = recipes(2)
    expect(batch(scope: Recipe.where(id: keep.id)).generations.map(&:sample_id)).to eq([ keep.id ])
    ImageGeneration.delete_all
    expect(batch(ids: [ other.id ]).generations.map(&:sample_id)).to eq([ other.id ])
    ImageGeneration.delete_all
    expect(batch(ids: []).queued).to eq(0)
  end

  it "caps a batch and reports what is left" do
    stub_const("Images::StartBatch::CAP", 3)
    recipes(5)

    expect(batch).to have_attributes(queued: 3, capped: 2)
  end

  it "stops when the monthly budget runs out" do
    allow(Rails.env).to receive(:test?).and_return(false)
    style.update!(provider: "fal", model: "fal-ai/flux/dev") # 0.025 USD each
    organization.update!(image_monthly_budget_usd: "0.06")
    recipes(5)

    result = batch(env: { "FAL_KEY" => "k" })

    expect(result).to have_attributes(queued: 2, skipped_quota: 3)
    expect(result).to be_success
  end

  it "fails with quota_exceeded when the budget allows none" do
    allow(Rails.env).to receive(:test?).and_return(false)
    style.update!(provider: "fal", model: "fal-ai/flux/dev")
    organization.update!(image_monthly_budget_usd: "0.01")
    recipes(2)

    result = batch(env: { "FAL_KEY" => "k" })

    expect(result.error).to eq(:quota_exceeded)
    expect(result.error_message).to eq("Has alcanzado el presupuesto mensual de imágenes de IA.")
    expect(ImageGeneration.count).to eq(0)
  end

  it "refuses without a style, with an unknown kind and without permission" do
    style.update!(active: false)
    recipes(1)
    expect(batch.error).to eq(:no_style)
    style.update!(active: true)
    expect(batch(kind: "food").error).to eq(:invalid_kind)
    expect(batch(actor: create(:user)).error).to eq(:forbidden)
    expect(batch(actor: create(:admin)).error).to eq(:forbidden)
    expect(ImageGeneration.count).to eq(0)
  end

  it "gives an assistant only the drafts" do
    assistant = create(:membership, :assistant, organization: organization).user
    recipes(2)
    draft = recipes(1, status: "draft").first

    expect(batch(actor: assistant).generations.map(&:sample_id)).to eq([ draft.id ])
  end

  it "lets staff batch the global catalog with the global style" do
    global_style = create(:image_style, :global, :active)
    create_list(:recipe, 2)
    recipes(1)

    result = described_class.call(organization: nil, kind: "recipe", actor: create(:admin))

    expect(result.queued).to eq(2)
    expect(result.generations.map(&:image_style).uniq).to eq([ global_style ])
  end

  describe ".estimate" do
    it "previews the batch without queuing anything" do
      allow(Rails.env).to receive(:test?).and_return(false)
      style.update!(provider: "fal", model: "fal-ai/flux/dev")
      organization.update!(image_monthly_budget_usd: "0.06")
      recipes(5)

      estimate = described_class.estimate(organization: organization, kind: "recipe", actor: owner,
                                          env: { "FAL_KEY" => "k" })

      expect(estimate).to have_attributes(style: style, candidates: 5, will_queue: 2, skipped_quota: 3, capped: 0,
                                          unit_cost_usd: BigDecimal("0.025"),
                                          estimated_cost_usd: BigDecimal("0.05"),
                                          remaining_budget_usd: BigDecimal("0.06"), error: nil)
      expect(ImageGeneration.count).to eq(0)
    end

    it "reports the same errors as call" do
      style.update!(active: false)

      expect(described_class.estimate(organization: organization, kind: "recipe", actor: owner).error).to eq(:no_style)
      expect(described_class.estimate(organization: organization, kind: "recipe", actor: create(:user)).error)
        .to eq(:forbidden)
    end
  end
end
