# frozen_string_literal: true

require "rails_helper"

# Item generations (NUTRI-058); previews are covered by run_preview_spec.
RSpec.describe Images::RunGeneration do
  let(:organization) { create(:organization) }
  let(:style) { create(:image_style, organization: organization) }
  let(:recipe) { create(:recipe, :private_item, organization: organization) }
  let(:generation) do
    create(:image_generation, :item, image_style: style, sample: recipe, estimated_cost_usd: "0.035", seed: 9)
  end
  let(:failing) do
    instance_double(Images::FalProvider).tap { |p| allow(p).to receive(:generate).and_raise(Images::ProviderError, "500") }
  end

  it "makes a succeeded item generation a pending draft, leaves the item alone and records the cost" do
    described_class.call(generation)

    generation.reload
    expect(generation).to have_attributes(status: "succeeded", review_status: "pending", purpose: "item")
    expect(generation.image).to be_attached
    expect(generation.image.filename.to_s).to eq("item-#{generation.id}.png")
    expect(recipe.reload).to have_attributes(image_url: nil, image_origin: nil)
    usage = AiUsage.find_by!(image_generation: generation)
    expect(usage).to have_attributes(organization: organization, model: "fake/fake-v1", input_tokens: 0,
                                     output_tokens: 0, cost_usd: BigDecimal("0.035"))
  end

  it "leaves previews without a review status but records their cost too" do
    preview = create(:image_generation, image_style: style, estimated_cost_usd: "0.02")

    described_class.call(preview)

    expect(preview.reload).to have_attributes(status: "succeeded", review_status: nil)
    expect(AiUsage.where(image_generation: preview).count).to eq(1)
  end

  it "does not touch the AI token quota" do
    described_class.call(generation)

    expect(AiUsage.in_month(Time.current).total_tokens).to eq(0)
    expect(Ai::Quota.new(organization).used).to eq(0)
  end

  it "puts a transient provider failure back in the queue with attempts + 1, up to the retry limit" do
    described_class.call(generation, provider: failing)
    expect(generation.reload).to have_attributes(status: "queued", attempts: 1, started_at: nil, error_code: nil)

    described_class.call(generation, provider: failing)
    expect(generation.reload).to have_attributes(status: "queued", attempts: 2)

    described_class.call(generation, provider: failing)
    expect(generation.reload).to have_attributes(status: "failed", error_code: "provider_error", attempts: 2,
                                                 review_status: nil)
    expect(AiUsage.count).to eq(0)
  end

  it "succeeds on a retry" do
    described_class.call(generation, provider: failing)

    described_class.call(generation)

    expect(generation.reload).to have_attributes(status: "succeeded", review_status: "pending", attempts: 1)
  end

  it "does not retry a missing sample" do
    recipe.destroy!

    described_class.call(generation)

    expect(generation.reload).to have_attributes(status: "failed", error_code: "sample_missing", attempts: 0)
  end

  it "never retries a preview" do
    preview = create(:image_generation, image_style: style)

    described_class.call(preview, provider: failing)

    expect(preview.reload).to have_attributes(status: "failed", attempts: 0)
  end
end
