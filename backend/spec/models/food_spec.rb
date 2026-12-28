# frozen_string_literal: true

require "rails_helper"

RSpec.describe Food, type: :model do
  it "has a valid factory" do
    expect(build(:food)).to be_valid
  end

  # NUTRI-045: private foods use the closed allergy values (Profile::ALLERGIES).
  describe "allergens" do
    let(:organization) { create(:organization) }

    it "accepts known values on a private food" do
      expect(build(:food, organization: organization, allergens: %w[gluten frutos_secos])).to be_valid
    end

    it "rejects unknown values on a private food" do
      food = build(:food, organization: organization, allergens: %w[gluten avena])

      expect(food).not_to be_valid
      expect(food.errors.full_messages).to include("Alérgenos incluye valores no admitidos: avena")
    end

    it "keeps accepting the backoffice's free text on global foods" do
      expect(build(:food, allergens: %w[gluten avena])).to be_valid
    end

    it "does not block unrelated updates of a private food holding a legacy value" do
      food = create(:food, organization: organization)
      food.update_column(:allergens, %w[avena])

      expect(food.update(name: "Renamed")).to be(true)
    end
  end

  describe "#saved_change_to_macros?" do
    it "is true after a per-100 g macro changes" do
      food = create(:food)
      food.update!(protein_100g: 9)

      expect(food.saved_change_to_macros?).to be(true)
    end

    it "is false after an unrelated change" do
      food = create(:food)
      food.update!(name: "Other")

      expect(food.saved_change_to_macros?).to be(false)
    end
  end

  it "refuses deletion while a recipe uses it" do
    food = create(:recipe_food).food

    expect(food.destroy).to be(false)
    expect(described_class.exists?(food.id)).to be(true)
  end
end
