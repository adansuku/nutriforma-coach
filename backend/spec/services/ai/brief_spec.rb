# frozen_string_literal: true

require "rails_helper"

RSpec.describe Ai::Brief do
  def brief(**params)
    described_class.new({ kind: "recipe" }.merge(params))
  end

  it "is valid with the defaults of a recipe brief (count 5)" do
    expect(brief).to be_valid
    expect(brief.count).to eq(5)
  end

  it "requires an existing sport for exercises" do
    expect(brief(kind: "exercise")).not_to be_valid
    expect(brief(kind: "exercise", sport: "curling")).not_to be_valid
    expect(brief(kind: "exercise", sport: "strength", level: "beginner", equipment: "home")).to be_valid
  end

  it "rejects an unknown kind, a count outside 1–10 and unknown level/equipment/meal type" do
    expect(brief(kind: "block")).not_to be_valid
    expect(brief(count: 0)).not_to be_valid
    expect(brief(count: 11)).not_to be_valid
    expect(brief(count: "x")).not_to be_valid
    expect(brief(kind: "exercise", sport: "strength", level: "pro")).not_to be_valid
    expect(brief(equipment: "castle")).not_to be_valid
    expect(brief(meal_type: "brunch")).not_to be_valid
  end

  it "limits goal to 200 and notes to 500 characters" do
    expect(brief(goal: "a" * 201)).not_to be_valid
    expect(brief(notes: "a" * 501)).not_to be_valid
    expect(brief(goal: "a" * 200, notes: "a" * 500)).to be_valid
  end

  it "only accepts known diets and allergens, with an i18n message" do
    invalid = brief(diet: %w[gluten_free keto], excluded_allergens: %w[huevo soja])

    expect(invalid).not_to be_valid
    expect(invalid.errors.full_messages).to include("Dieta incluye valores no admitidos: keto",
                                                    "Alérgenos excluidos incluye valores no admitidos: soja")
  end

  it "cleans lists and strings and ignores unknown keys" do
    cleaned = brief(diet: [ "", " vegan " ], goal: "  ", hack: "x")

    expect(cleaned.diet).to eq(%w[vegan])
    expect(cleaned.goal).to be_nil
  end

  it "adds the allergens a diet implies to the excluded ones" do
    expect(brief(diet: %w[gluten_free lactose_free], excluded_allergens: %w[huevo]).forbidden_allergens)
      .to contain_exactly("huevo", "gluten", "lactosa")
  end

  it "tags recipes with the diet and the meal slot" do
    expect(brief(diet: %w[vegan], meal_type: "lunch").recipe_tags).to eq(%w[vegan lunch])
  end

  it "round-trips through a generation (to_h → from_generation)" do
    original = brief(diet: %w[vegan], goal: "fuerza", count: 3)
    generation = build(:ai_generation, kind: "recipe", count: 3, brief: original.to_h)

    expect(described_class.from_generation(generation).to_h).to eq(original.to_h)
  end
end
