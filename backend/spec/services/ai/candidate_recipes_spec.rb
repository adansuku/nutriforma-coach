# frozen_string_literal: true

require "rails_helper"

RSpec.describe Ai::CandidateRecipes do
  let(:organization) { create(:organization) }
  let(:flour) { create(:food, name: "Harina", allergens: %w[gluten]) }
  let!(:salad) { create(:recipe, name: "Ensalada", tags: %w[gluten_free vegan lunch]) }
  let!(:own) { create(:recipe, :private_item, organization: organization, name: "Propia", tags: %w[gluten_free]) }
  let!(:toast) { create(:recipe, name: "Tostada", tags: %w[breakfast]) }
  let!(:cake) { create(:recipe, name: "Bizcocho", tags: %w[gluten_free]) }

  before do
    create(:recipe_food, recipe: cake, food: flour)
    create(:recipe, name: "Sin kcal", kcal: 0)
    create(:recipe, name: "Kcal nulas", kcal: nil)
    create(:recipe, :draft, name: "Borrador")
    create(:recipe, :private_item, name: "De otra organización")
  end

  def candidates(**brief)
    described_class.for(organization: organization, brief: Ai::Brief.new({ kind: "nutrition_day" }.merge(brief)))
  end

  it "is the organization's published library with kcal, by name, with their allergens" do
    expect(candidates).to eq([ cake, salad, own, toast ])
    expect(candidates.first.allergens).to eq(%w[gluten])
  end

  it "keeps the recipes that meet the diet and have no forbidden allergen" do
    expect(candidates(diet: %w[gluten_free])).to eq([ salad, own ])
    expect(candidates(diet: %w[vegan])).to eq([ salad ])
    expect(candidates(excluded_allergens: %w[gluten])).to eq([ salad, own, toast ])
  end

  it "caps the list" do
    stub_const("#{described_class}::LIMIT", 1)

    expect(candidates).to eq([ cake ])
  end
end
