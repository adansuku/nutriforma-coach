# frozen_string_literal: true

require "rails_helper"

RSpec.describe Images::StartPreview do
  let(:organization) { create(:organization) }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let(:style) do
    create(:image_style, organization: organization, provider: "fal", model: "fal-ai/flux/dev", seed: 1234,
                         negative_prompt: "text", aspect_ratio: "4:3")
  end
  let(:recipe) { create(:recipe, :private_item, organization: organization, name: "Bowl propio") }

  def start(sample: recipe, actor: owner, target: style, sample_type: sample.class.name, env: {})
    described_class.call(style: target, sample_type: sample_type, sample_id: sample.id, actor: actor, env: env)
  end

  it "creates a queued generation with what actually runs and enqueues the job" do
    result = nil
    expect { result = start }.to have_enqueued_job(ImagePreviewJob)

    expect(result).to be_success
    expect(result.generation).to have_attributes(
      image_style: style, organization: organization, user: owner, admin: nil, sample: recipe, status: "queued",
      provider: "fake", model: "fake-v1", negative_prompt: "text", aspect_ratio: "4:3", seed: 1234,
      estimated_cost_usd: 0
    )
    expect(result.generation.prompt).to include("Subject: Bowl propio.")
    expect(ImagePreviewJob).to have_been_enqueued.with(result.generation.id)
  end

  context "outside test, with the provider's key" do
    before { allow(Rails.env).to receive(:test?).and_return(false) }

    it "stores the real provider, the style's model and its price" do
      generation = start(env: { "FAL_KEY" => "secret" }).generation

      expect(generation).to have_attributes(provider: "fal", model: "fal-ai/flux/dev",
                                            estimated_cost_usd: BigDecimal("0.025"), seed: 1234)
    end

    it "leaves the seed out for a provider that ignores it" do
      style.update!(provider: "openai", model: "gpt-image-1")

      generation = start(env: { "OPENAI_API_KEY" => "sk" }).generation

      expect(generation).to have_attributes(provider: "openai", seed: nil, estimated_cost_usd: BigDecimal("0.063"))
    end
  end

  it "picks a random seed when the style has none" do
    style.update!(seed: nil)

    seed = start.generation.seed

    expect(seed).to be_between(0, 2_147_483_647)
  end

  it "accepts the published global catalog and the organization's own items" do
    expect(start(sample: create(:recipe))).to be_success
    ImageGeneration.update_all(status: "succeeded")
    expect(start(sample: create(:recipe, :draft, :private_item, organization: organization))).to be_success
  end

  it "refuses samples out of reach or of another kind with sample_not_found" do
    [
      create(:recipe, :private_item), # another organization's
      create(:recipe, :draft), # a global draft is not in the library
      create(:exercise) # wrong kind
    ].each do |sample|
      result = start(sample: sample)
      expect(result.error).to eq(:sample_not_found)
      expect(result.error_message).to eq("Elige un elemento de muestra de tu biblioteca del mismo tipo que el estilo.")
    end
    expect(start(sample_type: "Exercise").error).to eq(:sample_not_found)
    expect(described_class.call(style: style, sample_type: "Recipe", sample_id: "nope", actor: owner).error)
      .to eq(:sample_not_found)
    expect(ImageGeneration.count).to eq(0)
  end

  it "refuses a second preview while one of the style is queued or running" do
    first = start.generation

    expect(start.error).to eq(:preview_in_progress)
    first.update!(status: "running")
    expect(start).not_to be_success
    first.update!(status: "failed", error_code: "provider_error")
    expect(start).to be_success
  end

  it "lets a global style preview any global catalog item, drafts included, never private ones" do
    global_style = create(:image_style, :global, :exercise)
    admin = create(:admin)

    result = start(target: global_style, sample: create(:exercise, :draft), actor: admin)

    expect(result).to be_success
    expect(result.generation).to have_attributes(organization: nil, user: nil, admin: admin)
    expect(start(target: global_style, sample: create(:exercise, :private_item), actor: admin).error)
      .to eq(:sample_not_found)
  end

  it "records the staff admin behind a support actor" do
    admin = create(:admin)

    generation = start(actor: SupportActor.new(admin: admin, organization: organization)).generation

    expect(generation).to have_attributes(user: nil, admin: admin)
  end
end
