# frozen_string_literal: true

require "rails_helper"

RSpec.describe Images::Discard do
  let(:organization) { create(:organization) }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let(:style) { create(:image_style, organization: organization) }
  let(:recipe) { create(:recipe, :private_item, organization: organization, image_url: "https://cdn.test/a.jpg", image_origin: "own") }
  let!(:draft) { create(:image_generation, :pending_draft, image_style: style, sample: recipe) }

  it "discards the draft, keeps its file and leaves the item alone" do
    result = described_class.call(generation: draft, actor: owner)

    expect(result).to be_success
    expect(draft.reload).to have_attributes(review_status: "discarded")
    expect(draft.reviewed_at).to be_present
    expect(draft.image).to be_attached
    expect(recipe.reload).to have_attributes(image_url: "https://cdn.test/a.jpg", image_origin: "own")
  end

  it "refuses what is no longer pending, other kinds and non-reviewers" do
    described_class.call(generation: draft, actor: owner)
    expect(described_class.call(generation: draft, actor: owner).error).to eq(:not_reviewable)

    preview = create(:image_generation, image_style: style, sample: recipe)
    expect(described_class.call(generation: preview, actor: owner).error).to eq(:item_not_found)

    other = create(:image_generation, :pending_draft, image_style: style, sample: recipe)
    expect(described_class.call(generation: other, actor: create(:user)).error).to eq(:forbidden)
    expect(other.reload.review_status).to eq("pending")
  end

  it "lets staff discard drafts of global items" do
    global_draft = create(:image_generation, :pending_draft, image_style: create(:image_style, :global),
                                                             organization: nil, sample: create(:recipe))

    expect(described_class.call(generation: global_draft, actor: create(:admin))).to be_success
  end
end
