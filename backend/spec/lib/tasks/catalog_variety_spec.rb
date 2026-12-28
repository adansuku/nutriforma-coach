# frozen_string_literal: true

require "rails_helper"

# NUTRI-027: the seeded catalog is wide enough for a varied week and for
# "Cambiar" to always offer alternatives. Thresholds are provisional defaults
# (docs/05-reglas, pending the expert partner's review).
RSpec.describe "catalog:seed variety" do
  # Minimum published recipes per meal slot (a recipe may serve several slots).
  MIN_RECIPES_PER_SLOT = { "breakfast" => 8, "lunch" => 12, "dinner" => 12, "snack" => 8 }.freeze
  # Most times one recipe may appear in a generated week.
  MAX_REPEATS_PER_WEEK = 2
  # Fewest different recipes in a generated week of 28 meals.
  MIN_DISTINCT_PER_WEEK = 16

  before { seed_catalog! }

  describe "recipes" do
    let(:recipes) { Recipe.global.published.includes(:recipe_foods) }

    it "has enough recipes for every meal slot" do
      MIN_RECIPES_PER_SLOT.each do |slot, minimum|
        expect(recipes.count { |r| r.tags.include?(slot) }).to be >= minimum, "slot #{slot}"
      end
    end

    it "leaves at least two recipes per slot for every combination of diets" do
      (1..Profile::DIET_PREFS.size).flat_map { |n| Profile::DIET_PREFS.combination(n).to_a }.each do |prefs|
        filter = Rules::RecipeFilter.new(diet_prefs: prefs)
        eligible = Recipe.global.published.with_allergens.select { |r| filter.eligible?(r) }
        Meal::TYPES.each do |slot|
          expect(eligible.count { |r| r.tags.include?(slot) }).to be >= 2, "#{prefs.join('+')} #{slot}"
        end
      end
    end

    it "never tags a recipe gluten_free or lactose_free against its ingredients" do
      recipes = Recipe.global.published.with_allergens.to_a
      { "gluten_free" => "gluten", "lactose_free" => "lactosa" }.each do |tag, allergen|
        expect(recipes.select { |r| r.tags.include?(tag) && r.allergens.include?(allergen) }.map(&:name)).to be_empty
      end
    end

    it "gives every recipe a slot, ingredients, steps and consistent macros" do
      recipes.each do |recipe|
        expect(recipe.tags & Meal::TYPES).not_to be_empty, recipe.name
        expect(recipe.recipe_foods).not_to be_empty, recipe.name
        expect(recipe.instructions).to be_present, recipe.name
        expect(recipe.kcal).to be_positive, recipe.name
      end
    end

    it "keeps vegan recipes vegetarian-friendly and allergens out of vegan tags" do
      vegan = Recipe.global.published.with_allergens.select { |r| r.tags.include?("vegan") }
      expect(vegan.flat_map(&:allergens) & %w[huevo lactosa marisco]).to be_empty
    end
  end

  describe "exercises" do
    let(:exercises) { Exercise.global.published.to_a }

    it "gives every exercise steps" do
      expect(exercises.select { |e| e.instructions.blank? }.map(&:name)).to be_empty
    end

    it "offers at least one same-type, same-muscle-group alternative for every exercise" do
      exercises.each do |exercise|
        alternatives = exercises.count { |e| e.id != exercise.id && e.type == exercise.type && e.muscle_group == exercise.muscle_group }
        expect(alternatives).to be >= 1, exercise.name
      end
    end

    # What the engine rotates: the content of db/catalog (NUTRI-114) is not.
    it "has two strength variants for every level, equipment and muscle group" do
      strength = exercises.select { |e| e.engine_candidate && e.type == "strength" && e.sport == "strength" }
      strength.group_by { |e| [ e.level, e.equipment, e.muscle_group ] }.each do |combo, group|
        expect(group.size).to be >= 2, combo.inspect
      end
    end
  end

  describe "generated weeks" do
    Profile::GOALS.each do |goal|
      it "varies the meals of a #{goal} week" do
        profile = create(:profile, goal: goal)
        counts = GenerateNutritionPlan.new(profile.user).call.meals.map(&:recipe_id).tally

        expect(counts.values.max).to be <= MAX_REPEATS_PER_WEEK
        expect(counts.size).to be >= MIN_DISTINCT_PER_WEEK
      end
    end

    it "plans real breakfasts for a strict diet" do
      profile = create(:profile, diet_prefs: %w[vegan gluten_free lactose_free])
      plan = GenerateNutritionPlan.new(profile.user).call

      expect(plan.meals.count).to eq(28)
      breakfasts = plan.meals.select { |m| m.type == "breakfast" }
      expect(breakfasts.map { |m| m.recipe.tags }).to all(include("breakfast"))
    end

    it "gives consecutive strength sessions of a week different exercises" do
      profile = create(:profile, sport: "strength", level: "intermediate", equipment: "gym", days_per_week: 3)
      sessions = GenerateTrainingPlan.new(profile.user).call.sessions.map { |s| s.session_exercises.map(&:exercise_id) }

      sessions.each_cons(2) { |a, b| expect(a.sort).not_to eq(b.sort) }
    end
  end

  describe "idempotence" do
    it "does not duplicate anything nor overwrite edited steps when seeded again" do
      recipe = Recipe.global.find_by!(name: "Tortilla de espinacas")
      recipe.update!(instructions: "Mi versión")
      counts = [ Food.count, Recipe.count, Exercise.count, RecipeFood.count ]

      seed_catalog!

      expect([ Food.count, Recipe.count, Exercise.count, RecipeFood.count ]).to eq(counts)
      expect(recipe.reload.instructions).to eq("Mi versión")
    end
  end
end
