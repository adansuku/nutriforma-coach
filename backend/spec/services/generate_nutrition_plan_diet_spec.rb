# frozen_string_literal: true

require "rails_helper"

# NUTRI-022: the plan never includes a recipe with a declared allergen or
# that violates the declared diet. End-to-end against the real seed
# catalog (NUTRI-007 pattern), not factories.
RSpec.describe GenerateNutritionPlan do
  before { seed_catalog! }

  it "never includes a recipe with a declared allergen" do
    profile = create(:profile, allergies: %w[frutos_secos])
    plan = described_class.new(profile.user, week: 1).call

    recipe_ids = plan.meals.map(&:recipe_id).uniq
    allergen_recipe_ids = Recipe.joins(:foods).where(foods: { name: %w[Almendras Nueces] }).pluck(:id)
    expect(recipe_ids & allergen_recipe_ids).to be_empty
  end

  it "a vegetarian user never receives meat or fish" do
    profile = create(:profile, diet_prefs: %w[vegetarian])
    plan = described_class.new(profile.user, week: 1).call

    recipe_ids = plan.meals.map(&:recipe_id).uniq
    meat_fish_recipe_ids = Recipe.where.not("'vegetarian' = ANY(tags) OR 'vegan' = ANY(tags)").pluck(:id)
    expect(recipe_ids & meat_fish_recipe_ids).to be_empty
  end

  it "respects a strict diet combination without ever serving a non-matching recipe" do
    profile = create(:profile, diet_prefs: %w[vegan gluten_free lactose_free])
    generator = described_class.new(profile.user, week: 1)
    plan = generator.call

    served_tags = plan.meals.map { |m| Recipe.find(m.recipe_id).tags }
    expect(served_tags).to all(include("vegan", "gluten_free", "lactose_free"))
    expect(plan.meals.count + generator.unfilled_meals.count).to eq(28)
  end

  it "reports unfilled meals instead of serving something forbidden when no recipe is eligible at all" do
    profile = create(:profile)
    # Stubbed to zero candidates rather than chasing a seed combination
    # that happens to exhaust every recipe today (fragile against future
    # seed changes) — what this proves is the generator's own behavior
    # under total exhaustion: zero candidates -> zero planned meals, never
    # a crash or a forbidden recipe filled in as a fallback.
    allow(Recipe).to receive(:published).and_return(Recipe.none)

    plan = described_class.new(profile.user, week: 1).call

    expect(plan.meals).to be_empty
  end

  it "does not filter anything for a profile with no declared restrictions" do
    profile = create(:profile)
    plan = described_class.new(profile.user, week: 1).call

    expect(plan.meals.count).to eq(28)
  end
end
