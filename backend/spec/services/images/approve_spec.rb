# frozen_string_literal: true

require "rails_helper"

RSpec.describe Images::Approve do
  let(:organization) { create(:organization) }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let(:style) { create(:image_style, organization: organization, provider: "fal", model: "fal-ai/flux/dev") }
  let(:recipe) do
    create(:recipe, :private_item, organization: organization, image_url: "https://cdn.test/old.jpg",
                                   image_origin: "own", image_credit: "Mine")
  end
  let!(:draft) do
    create(:image_generation, :pending_draft, image_style: style, sample: recipe, provider: "fake", model: "fake-v1")
  end

  it "puts the permanent blob URL, the ai origin and the credit on the item and approves the draft" do
    result = described_class.call(generation: draft, actor: owner)

    expect(result).to be_success
    expect(result.item).to eq(recipe)
    recipe.reload
    expect(recipe.image_origin).to eq("ai")
    expect(recipe.image_credit).to eq("IA · Proveedor de prueba fake-v1")
    expect(recipe.image_url).to start_with("http://example.com/rails/active_storage/blobs/redirect/")
    expect(recipe.image_url).to end_with(draft.image.filename.to_s)
    expect(draft.reload).to have_attributes(review_status: "approved")
    expect(draft.reviewed_at).to be_present
  end

  it "discards the item's other pending drafts and keeps the previous image's records" do
    other = create(:image_generation, :pending_draft, image_style: style, sample: recipe)
    elsewhere = create(:image_generation, :pending_draft, image_style: style,
                                                          sample: create(:recipe, :private_item, organization: organization))
    previous = create(:image_generation, :pending_draft, image_style: style, sample: recipe)
    previous.update!(review_status: "approved")

    described_class.call(generation: draft, actor: owner)

    expect(other.reload.review_status).to eq("discarded")
    expect(elsewhere.reload.review_status).to eq("pending")
    expect(previous.reload.review_status).to eq("approved")
    expect(previous.image).to be_attached
  end

  it "refuses what is not a pending, succeeded draft with its image" do
    ImageGeneration.where(id: draft.id).update_all(review_status: "approved")
    result = described_class.call(generation: draft.reload, actor: owner)
    expect(result.error).to eq(:not_reviewable)
    expect(result.error_message).to eq("Este borrador de imagen ya no está pendiente de revisión.")

    queued = create(:image_generation, :item, image_style: style, sample: recipe)
    expect(described_class.call(generation: queued, actor: owner).error).to eq(:not_reviewable)
    preview = create(:image_generation, image_style: style, sample: recipe)
    expect(described_class.call(generation: preview, actor: owner).error).to eq(:item_not_found)
    expect(recipe.reload.image_origin).to eq("own")
  end

  it "approves a draft only once" do
    described_class.call(generation: draft, actor: owner)

    expect(described_class.call(generation: draft, actor: owner).error).to eq(:not_reviewable)
  end

  it "refuses a missing item" do
    recipe.destroy!

    expect(described_class.call(generation: draft.reload, actor: owner).error).to eq(:item_not_found)
  end

  it "needs update permission on the item" do
    assistant = create(:membership, :assistant, organization: organization).user
    recipe.update!(status: "published")

    expect(described_class.call(generation: draft, actor: assistant).error).to eq(:forbidden)
    expect(described_class.call(generation: draft, actor: create(:user)).error).to eq(:forbidden)
    expect(recipe.reload.image_origin).to eq("own")
    expect(draft.reload.review_status).to eq("pending")

    recipe.update!(status: "draft")
    expect(described_class.call(generation: draft, actor: assistant)).to be_success
  end

  it "refuses another organization's owner, and staff on a private item" do
    outsider = create(:membership, :owner).user

    expect(described_class.call(generation: draft, actor: outsider).error).to eq(:forbidden)
    expect(described_class.call(generation: draft, actor: create(:admin)).error).to eq(:forbidden)
  end

  it "lets staff approve for global items, and a support actor for the organization" do
    global = create(:exercise)
    global_draft = create(:image_generation, :pending_draft, image_style: create(:image_style, :global, :exercise),
                                                             sample: global, organization: nil)

    expect(described_class.call(generation: global_draft, actor: owner).error).to eq(:forbidden)
    expect(described_class.call(generation: global_draft, actor: create(:admin))).to be_success
    expect(global.reload.image_origin).to eq("ai")

    support = SupportActor.new(admin: create(:admin), organization: organization)
    expect(described_class.call(generation: draft, actor: support)).to be_success
  end

  it "reports an item that cannot be saved without approving" do
    allow_any_instance_of(Recipe).to receive(:update!).and_raise(ActiveRecord::RecordInvalid)

    result = described_class.call(generation: draft, actor: owner)

    expect(result.error).to eq(:item_invalid)
    expect(draft.reload.review_status).to eq("pending")
  end
end
