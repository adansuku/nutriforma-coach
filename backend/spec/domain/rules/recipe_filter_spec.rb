# frozen_string_literal: true

require "rails_helper"

RSpec.describe Rules::RecipeFilter do
  RecipeCandidate = Struct.new(:tags, :allergens)

  def recipe(tags: [], allergens: [])
    RecipeCandidate.new(tags, allergens)
  end

  describe "allergies (hard constraint)" do
    it "excludes a recipe whose allergens intersect the user's allergies" do
      filter = described_class.new(allergies: %w[frutos_secos])
      expect(filter.eligible?(recipe(allergens: %w[frutos_secos]))).to be false
    end

    it "accepts a recipe with no matching allergen" do
      filter = described_class.new(allergies: %w[frutos_secos])
      expect(filter.eligible?(recipe(allergens: %w[lactosa]))).to be true
    end

    it "accepts any recipe when the user declared no allergies" do
      filter = described_class.new(allergies: [])
      expect(filter.eligible?(recipe(allergens: %w[frutos_secos marisco gluten]))).to be true
    end
  end

  describe "diet" do
    it "excludes a recipe that lacks a declared diet tag" do
      filter = described_class.new(diet_prefs: %w[vegetarian])
      expect(filter.eligible?(recipe(tags: %w[gluten_free]))).to be false
    end

    it "accepts a recipe that carries the declared diet tag" do
      filter = described_class.new(diet_prefs: %w[vegetarian])
      expect(filter.eligible?(recipe(tags: %w[vegetarian high_fiber]))).to be true
    end

    it "treats a vegan-tagged recipe as satisfying vegetarian, even without the tag repeated" do
      filter = described_class.new(diet_prefs: %w[vegetarian])
      # Real seed case: "Kombucha con fresas" carries vegan but not vegetarian.
      expect(filter.eligible?(recipe(tags: %w[vegan gluten_free lactose_free fermented]))).to be true
    end

    it "requires every declared diet preference at once (vegan AND gluten_free)" do
      filter = described_class.new(diet_prefs: %w[vegan gluten_free])
      expect(filter.eligible?(recipe(tags: %w[vegan]))).to be false
      expect(filter.eligible?(recipe(tags: %w[vegan gluten_free]))).to be true
    end

    it "ignores an unknown diet value (legacy free text) instead of excluding the whole catalog" do
      filter = described_class.new(diet_prefs: [ "Vegetariano", "gluten_free" ])
      expect(filter.eligible?(recipe(tags: %w[gluten_free]))).to be true
      expect(filter.eligible?(recipe(tags: %w[vegan]))).to be false
    end
  end

  it "combines diet and allergy constraints" do
    filter = described_class.new(diet_prefs: %w[vegetarian], allergies: %w[frutos_secos])
    expect(filter.eligible?(recipe(tags: %w[vegetarian], allergens: %w[frutos_secos]))).to be false
    expect(filter.eligible?(recipe(tags: %w[vegetarian], allergens: []))).to be true
  end
end
