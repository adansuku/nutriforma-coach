# frozen_string_literal: true

require "rails_helper"

# NUTRI-047: diet tags and allergens derived from a block's recipes (pure Ruby).
RSpec.describe Nutrition::BlockDiet do
  let(:candidate_class) { Struct.new(:tags, :allergens) }
  let(:prefs) { %w[vegetarian vegan gluten_free lactose_free] }

  def candidate(tags, allergens)
    candidate_class.new(tags, allergens)
  end

  it "keeps the diets every recipe satisfies (a vegan recipe satisfies vegetarian)" do
    recipes = [ candidate(%w[vegan gluten_free], []), candidate(%w[vegetarian gluten_free], []) ]

    expect(described_class.diet_tags(recipes, prefs: prefs)).to eq(%w[vegetarian gluten_free])
  end

  it "has no diet tags without recipes or when one recipe has none" do
    expect(described_class.diet_tags([], prefs: prefs)).to eq([])
    expect(described_class.diet_tags([ candidate(%w[vegan], []), candidate(nil, nil) ], prefs: prefs)).to eq([])
  end

  it "joins the recipes' allergens, sorted and without repeats" do
    recipes = [ candidate([], %w[lactosa frutos_secos]), candidate([], [ "gluten", nil, "lactosa" ]),
                candidate([], nil) ]

    expect(described_class.allergens(recipes)).to eq(%w[frutos_secos gluten lactosa])
  end
end
