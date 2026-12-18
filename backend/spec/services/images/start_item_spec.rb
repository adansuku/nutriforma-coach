# frozen_string_literal: true

require "rails_helper"

RSpec.describe Images::StartItem do
  let(:organization) { create(:organization) }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let!(:style) do
    create(:image_style, :active, organization: organization, provider: "fal", model: "fal-ai/flux/dev", seed: 1234,
                                  negative_prompt: "text", aspect_ratio: "4:3")
  end
  let(:recipe) { create(:recipe, :private_item, organization: organization, name: "Bowl propio") }

  def start(item: recipe, actor: owner, **options)
    described_class.call(item: item, actor: actor, **options)
  end

  it "queues a draft generation with what actually runs and enqueues the job" do
    result = nil
    expect { result = start }.to have_enqueued_job(ImageItemJob)

    expect(result).to be_success
    expect(result.generation).to have_attributes(
      image_style: style, organization: organization, user: owner, admin: nil, sample: recipe, purpose: "item",
      status: "queued", review_status: nil, provider: "fake", model: "fake-v1", negative_prompt: "text",
      aspect_ratio: "4:3", seed: 1234, estimated_cost_usd: 0, variation_note: nil, batch_id: nil, attempts: 0
    )
    expect(result.generation.prompt).to include("Subject: Bowl propio.")
    expect(ImageItemJob).to have_been_enqueued.with(result.generation.id)
    expect(recipe.reload.image_url).to be_nil
  end

  it "stores the real provider and its price outside test, with the key" do
    allow(Rails.env).to receive(:test?).and_return(false)

    generation = start(env: { "FAL_KEY" => "secret" }).generation

    expect(generation).to have_attributes(provider: "fal", model: "fal-ai/flux/dev",
                                          estimated_cost_usd: BigDecimal("0.025"))
  end

  it "falls back to the global style when the organization has none" do
    style.update!(active: false)
    global = create(:image_style, :global, :active)

    expect(start.generation.image_style).to eq(global)
  end

  it "refuses with no_style when no style applies" do
    style.update!(active: false)

    result = start

    expect(result.error).to eq(:no_style)
    expect(result.error_message).to eq("Aún no hay un estilo de imagen activo para este tipo de elemento.")
    expect(ImageGeneration.count).to eq(0)
  end

  it "adds a variation note to the prompt and refuses a long one" do
    generation = start(note: "  more rustic  ").generation

    expect(generation).to have_attributes(variation_note: "more rustic")
    expect(generation.prompt.lines.last.chomp).to eq("Variation: more rustic")
    expect(start(note: "x" * 201).error).to eq(:invalid_note)
  end

  it "uses the style's seed for the first image and a random one for regenerations" do
    first = start.generation
    first.update!(status: "failed", error_code: "provider_error")

    second = start.generation

    expect(first.seed).to eq(1234)
    expect(second.seed).not_to eq(1234)
  end

  it "refuses a second generation while one of the item is queued or running, but not behind a pending draft" do
    first = start.generation

    expect(start.error).to eq(:generation_in_progress)
    first.update!(status: "running")
    expect(start.error).to eq(:generation_in_progress)
    first.update!(status: "succeeded", review_status: "pending")
    expect(start).to be_success
  end

  it "refuses with quota_exceeded over the monthly image budget and queues nothing" do
    organization.update!(image_monthly_budget_usd: "0.02")
    allow(Rails.env).to receive(:test?).and_return(false)

    result = start(env: { "FAL_KEY" => "k" })

    expect(result.error).to eq(:quota_exceeded)
    expect(result.error_message).to eq("Has alcanzado el presupuesto mensual de imágenes de IA.")
    expect(ImageGeneration.count).to eq(0)
  end

  it "needs generate_ai on the item's organization" do
    coach = create(:membership, organization: organization).user

    expect(start(actor: coach)).to be_success
    ImageGeneration.update_all(status: "failed")
    expect(start(actor: create(:user)).error).to eq(:forbidden)
    expect(start(actor: create(:user, :coach)).error).to eq(:forbidden)
  end

  it "lets an assistant generate only for drafts" do
    assistant = create(:membership, :assistant, organization: organization).user
    published = create(:recipe, :private_item, organization: organization, status: "published")
    draft = create(:recipe, :private_item, :draft, organization: organization)

    expect(start(item: published, actor: assistant).error).to eq(:forbidden)
    expect(start(item: draft, actor: assistant)).to be_success
  end

  it "refuses another organization's item" do
    other = create(:recipe, :private_item)

    expect(start(item: other).error).to eq(:forbidden)
  end

  it "keeps global items for staff, with the global style" do
    global_style = create(:image_style, :global, :active, :exercise)
    exercise = create(:exercise)
    admin = create(:admin)

    expect(start(item: exercise, actor: owner).error).to eq(:forbidden)
    result = start(item: exercise, actor: admin)

    expect(result).to be_success
    expect(result.generation).to have_attributes(organization: nil, user: nil, admin: admin, image_style: global_style)
  end

  it "records the staff admin behind a support actor" do
    admin = create(:admin)

    generation = start(actor: SupportActor.new(admin: admin, organization: organization)).generation

    expect(generation).to have_attributes(user: nil, admin: admin, organization: organization)
  end

  it "refuses a style of another kind or organization and non-library records" do
    expect(start(style: create(:image_style, :exercise, organization: organization)).error).to eq(:no_style)
    expect(start(style: create(:image_style)).error).to eq(:no_style)
    expect(start(item: create(:food)).error).to eq(:item_not_found)
    expect(start(item: Recipe.new).error).to eq(:item_not_found)
  end
end
