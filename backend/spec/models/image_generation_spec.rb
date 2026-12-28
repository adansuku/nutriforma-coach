# frozen_string_literal: true

require "rails_helper"

RSpec.describe ImageGeneration do
  let(:now) { Time.zone.parse("2026-12-18 12:00") }

  it "is valid with the factory defaults" do
    expect(build(:image_generation)).to be_valid
  end

  it "accepts only the known statuses, error codes and sample types" do
    expect(build(:image_generation, status: "partial")).not_to be_valid
    expect(build(:image_generation, error_code: "quota_exceeded")).not_to be_valid
    expect(build(:image_generation, sample_type: "Food", sample_id: SecureRandom.uuid)).not_to be_valid
    described_class::ERROR_CODES.each do |code|
      expect(build(:image_generation, status: "failed", error_code: code)).to be_valid
    end
  end

  it "requires the provider, model, prompt and aspect ratio, and a non-negative cost" do
    %i[provider model prompt aspect_ratio].each do |attribute|
      expect(build(:image_generation, attribute => nil)).not_to be_valid
    end
    expect(build(:image_generation, estimated_cost_usd: -1)).not_to be_valid
  end

  it "reads its sample polymorphically, nil once the sample is gone" do
    exercise = create(:exercise)
    generation = create(:image_generation, image_style: create(:image_style, :exercise), sample: exercise)

    expect(generation.reload.sample).to eq(exercise)
    exercise.destroy!
    expect(generation.reload.sample).to be_nil
  end

  it ".stale picks queued/running generations older than 30 minutes" do
    stale = create(:image_generation, status: "running", created_at: now - 31.minutes)
    create(:image_generation, status: "queued", created_at: now - 29.minutes)
    create(:image_generation, status: "succeeded", created_at: now - 2.hours)

    expect(described_class.stale(now)).to eq([ stale ])
  end

  it ".monthly_cost_usd sums this month's non-failed generations of a scope" do
    style = create(:image_style)
    organization = style.organization
    create(:image_generation, image_style: style, estimated_cost_usd: 0.035, created_at: now)
    create(:image_generation, image_style: style, status: "succeeded", estimated_cost_usd: 0.04, created_at: now)
    create(:image_generation, image_style: style, status: "failed", estimated_cost_usd: 0.5, created_at: now)
    create(:image_generation, image_style: style, estimated_cost_usd: 1, created_at: now - 1.month)
    create(:image_generation, image_style: create(:image_style, :global), estimated_cost_usd: 0.063, created_at: now)

    expect(described_class.monthly_cost_usd(organization, now: now)).to eq(BigDecimal("0.075"))
    expect(described_class.monthly_cost_usd(nil, now: now)).to eq(BigDecimal("0.063"))
  end

  describe "item images (NUTRI-058)" do
    it "defaults to a preview without review status, and accepts item generations" do
      generation = create(:image_generation)

      expect(generation).to have_attributes(purpose: "preview", review_status: nil, attempts: 0, batch_id: nil)
      expect(generation).not_to be_item
      expect(build(:image_generation, :item)).to be_valid
      expect(build(:image_generation, :item)).to be_item
    end

    it "validates purpose, review status and the variation note length" do
      expect(build(:image_generation, purpose: "avatar")).not_to be_valid
      expect(build(:image_generation, review_status: "done")).not_to be_valid
      described_class::REVIEW_STATUSES.each { |status| expect(build(:image_generation, :item, review_status: status)).to be_valid }
      expect(build(:image_generation, variation_note: "x" * 200)).to be_valid
      expect(build(:image_generation, variation_note: "x" * 201)).not_to be_valid
    end

    it "scopes previews, items, pending drafts and the generations of one item" do
      style = create(:image_style)
      recipe = create(:recipe)
      preview = create(:image_generation, image_style: style, sample: recipe)
      item = create(:image_generation, :item, image_style: style, sample: recipe)
      pending = create(:image_generation, :pending_draft, image_style: style, sample: recipe)
      create(:image_generation, :item, image_style: style, review_status: "approved", status: "succeeded")

      expect(described_class.previews).to contain_exactly(preview)
      expect(described_class.for_items).to include(item, pending)
      expect(described_class.pending_review).to contain_exactly(pending)
      expect(described_class.for_item(recipe)).to contain_exactly(preview, item, pending)
    end

    it "keeps the cost rows when destroyed (nullify)" do
      generation = create(:image_generation, :item)
      usage = create(:ai_usage, image_generation: generation, organization: generation.organization)

      generation.destroy!

      expect(usage.reload.image_generation_id).to be_nil
    end
  end
end
