# frozen_string_literal: true

require "rails_helper"

# NUTRI-058 review: what item images must not break around them (the styles
# they were drawn with, the style previews, the library forms and deletions).
RSpec.describe "Item images and their surroundings" do
  include ActiveJob::TestHelper

  let(:organization) { create(:organization) }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let!(:style) { create(:image_style, :active, organization: organization) }
  let(:recipe) { create(:recipe, :private_item, organization: organization) }

  def draft_of(item, **attributes)
    create(:image_generation, :pending_draft, image_style: style, sample: item, **attributes)
  end

  describe "deleting a style" do
    it "is refused while it has item images, so an approved photo keeps its file" do
      draft = draft_of(recipe)
      Images::Approve.call(generation: draft, actor: owner)

      expect(perform_enqueued_jobs { style.destroy }).to be(false)

      expect(style.errors[:base]).to eq([ I18n.t("activerecord.errors.models.image_style.attributes.base.in_use") ])
      expect(ImageStyle.exists?(style.id)).to be(true)
      expect(draft.reload.image.blob.service.exist?(draft.image.blob.key)).to be(true)
    end

    it "is allowed with previews and failed item generations only" do
      create(:image_generation, image_style: style, sample: recipe, status: "succeeded")
      create(:image_generation, :item, image_style: style, sample: recipe, status: "failed", error_code: "provider_error")

      expect { style.destroy! }.to change(ImageGeneration, :count).by(-2)
    end

    it "still goes with its organization" do
      draft_of(recipe)
      recipe.destroy!

      expect { organization.reload.destroy! }.to change(ImageStyle, :count).by(-1)
    end
  end

  describe "style previews" do
    it "are not blocked by an item image of the same style in flight" do
      create(:image_generation, :item, image_style: style, sample: recipe)

      result = Images::StartPreview.call(style: style, sample_type: "Recipe", sample_id: recipe.id, actor: owner)

      expect(result).to be_success
    end

    it "stop when the monthly image budget is spent, and queue nothing" do
      allow(Images::Config).to receive(:price_for).and_return(BigDecimal("0.04"))
      organization.update!(image_monthly_budget_usd: "0.03")

      result = Images::StartPreview.call(style: style, sample_type: "Recipe", sample_id: recipe.id, actor: owner)

      expect(result.error).to eq(:quota_exceeded)
      expect(result.error_message).to eq(I18n.t("images.errors.quota_exceeded"))
      expect(ImageGeneration.count).to eq(0)
    end
  end

  describe "editing an item with an approved AI image" do
    before { Images::Approve.call(generation: draft_of(recipe), actor: owner) }

    it "stays valid and keeps the AI origin and credit when the form resubmits the same URL" do
      item = Recipe.find(recipe.id)
      credit = item.image_credit

      Library::SaveItem.update(item, attributes: { name: "Otro nombre", image_url: item.image_url })

      expect(item.reload).to have_attributes(name: "Otro nombre", image_origin: "ai", image_credit: credit)
    end

    it "becomes the coach's own photo, without the AI credit, when the URL changes" do
      item = Recipe.find(recipe.id)

      Library::SaveItem.update(item, attributes: { image_url: "https://cdn.test/mine.jpg" })

      expect(item.reload).to have_attributes(image_origin: "own", image_credit: nil)
    end

    it "can be duplicated with its image" do
      copy = Library::DuplicateItem.call(Recipe.find(recipe.id), organization: organization, user: owner)

      expect(copy).to have_attributes(image_url: recipe.reload.image_url, image_origin: "ai")
    end
  end

  describe "deleting an item" do
    it "takes its pending drafts out of the ones to review" do
      draft_of(recipe)
      kept = draft_of(create(:recipe, :private_item, organization: organization))
      recipe.destroy!

      expect(ImageGeneration.reviewable).to eq([ kept ])
    end
  end
end
