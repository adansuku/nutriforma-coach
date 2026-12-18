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

  describe "block kinds (NUTRI-056)" do
    it "always asks for one block, with the program and week defaults" do
      program = brief(kind: "training_program", sport: "trail", count: 7)
      week = brief(kind: "training_week", sport: "trail")

      expect(program).to be_valid
      expect(program).to have_attributes(count: 1, weeks: 4, days_per_week: 3)
      expect(week).to have_attributes(weeks: nil, days_per_week: 3)
      expect(brief(kind: "nutrition_day")).to have_attributes(count: 1, days_per_week: nil)
    end

    it "requires a sport for training kinds only" do
      expect(brief(kind: "training_session")).not_to be_valid
      expect(brief(kind: "training_session", sport: "curling")).not_to be_valid
      expect(brief(kind: "nutrition_week")).to be_valid
    end

    it "keeps weeks, days per week, minutes, kcal and meals within their ranges" do
      expect(brief(kind: "training_program", sport: "trail", weeks: 1)).not_to be_valid
      expect(brief(kind: "training_program", sport: "trail", weeks: 17)).not_to be_valid
      expect(brief(kind: "training_week", sport: "trail", days_per_week: 8)).not_to be_valid
      expect(brief(kind: "training_session", sport: "trail", session_minutes: 10)).not_to be_valid
      expect(brief(kind: "training_session", sport: "trail", session_minutes: 241)).not_to be_valid
      expect(brief(kind: "nutrition_day", kcal: 99)).not_to be_valid
      expect(brief(kind: "nutrition_day", kcal: 10_001)).not_to be_valid
      expect(brief(kind: "nutrition_day", meals_per_day: 7)).not_to be_valid
      expect(brief(kind: "nutrition_day", kcal: 2200, meals_per_day: 5)).to be_valid
    end

    it "only accepts known injury zones" do
      invalid = brief(kind: "training_session", sport: "trail", injury_areas: %w[rodilla codo pie])

      expect(invalid).not_to be_valid
      expect(invalid.errors.full_messages).to include("Zonas lesionadas incluye valores no admitidos: pie")
    end

    it "drops the fields that don't apply to the kind" do
      day = brief(kind: "nutrition_day", weeks: 8, days_per_week: 5, session_minutes: 60, injury_areas: %w[rodilla],
                  kcal: 2000)
      session = brief(kind: "training_session", sport: "trail", kcal: 2000, meals_per_day: 3, weeks: 8)

      expect(day).to have_attributes(weeks: nil, days_per_week: nil, session_minutes: nil, injury_areas: [], kcal: 2000)
      expect(session).to have_attributes(kcal: nil, meals_per_day: nil, weeks: nil)
    end

    it "keeps the item briefs' shape and drops block fields from them" do
      recipe = brief(weeks: 4, client_id: "x", injury_areas: %w[rodilla])

      expect(recipe.to_h.keys).not_to include("weeks", "client_id", "injury_areas")
      expect(recipe).to be_valid
    end

    it "round-trips a block brief through a generation" do
      original = brief(kind: "training_program", sport: "trail", weeks: 6, injury_areas: %w[rodilla], client_id: "abc")
      generation = build(:ai_generation, kind: "training_program", count: 1, brief: original.to_h)

      expect(described_class.from_generation(generation).to_h).to eq(original.to_h)
    end
  end
end
