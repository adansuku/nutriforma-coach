# frozen_string_literal: true

require "rails_helper"

# NUTRI-048: applying nutrition blocks (meal, day, week) to a client's
# plans: replace semantics, meal types, allergens, diets and the targets of
# the plans it creates.
RSpec.describe Calendar::ApplyBlock do
  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }
  let(:link) { create(:coach_client, :active, organization: organization, coach: coach) }
  let(:client) { link.client }
  let(:monday) { Date.new(2027, 1, 4) }
  let(:oats) { create(:recipe, name: "Avena", tags: %w[vegan]) }
  let(:salmon) { create(:recipe, name: "Salmón", tags: []) }

  def apply(block, **options)
    described_class.new(organization: organization, coach_client: link, block: block, performed_by: coach,
                        starts_on: monday, **options).call
  end

  def meals_on(date)
    Meal.joins(:nutrition_plan).where(nutrition_plans: { user_id: client.id })
        .where("nutrition_plans.starts_on + (meals.day - 1) = ?", date).order(:position)
  end

  def error_code(code)
    raise_error(Calendar::Error) { |error| expect(error.code).to eq(code) }
  end

  def with_allergen(recipe, allergen)
    create(:recipe_food, recipe: recipe, food: create(:food, allergens: [ allergen ]))
    recipe
  end

  let(:day) do
    recipe_block(organization, "nutrition_day", [
      { recipe: oats, meal_type: "breakfast", time: "07:30", servings: 1.5, notes: "Con fruta" },
      { recipe: salmon, meal_type: "dinner" }
    ], name: "Día tipo")
  end

  it "copies a nutrition day as meals with type, time, servings, notes and trace" do
    apply(day)

    expect(meals_on(monday).map { |m| [ m.position, m.type, m.recipe_id, m.time, m.servings, m.notes, m.origin ] })
      .to eq([ [ 0, "breakfast", oats.id, "07:30", 1.5, "Con fruta", "coach" ], [ 1, "dinner", salmon.id, nil, 1.0, nil, "coach" ] ])
    expect(meals_on(monday).map(&:source_block_id).uniq).to eq([ day.id ])
    plan = NutritionPlan.find_by!(user_id: client.id)
    expect(plan).to have_attributes(starts_on: monday, week: 1, origin: "coach", source_block_id: day.id)
  end

  it "lays a nutrition week's days on their dates" do
    week = composite_block(organization, "nutrition_week", { 0 => day, 3 => day })

    result = apply(week, until_on: monday + 13)

    dates = Meal.joins(:nutrition_plan).where(nutrition_plans: { user_id: client.id })
                .pluck(Arel.sql("nutrition_plans.starts_on + (meals.day - 1)")).uniq.sort
    expect(dates).to eq([ monday, monday + 3, monday + 7, monday + 10 ])
    expect(NutritionPlan.where(user_id: client.id).count).to eq(2)
    expect(result.report[:counts]).to include(meals: 8, plans_created: 2)
  end

  it "replace with a day removes all the date's meals (completed ones are kept)" do
    plan = create(:nutrition_plan, user: client, starts_on: monday)
    lunch = create(:meal, nutrition_plan: plan, day: 1, type: "lunch")
    snack = create(:meal, nutrition_plan: plan, day: 1, type: "snack", position: 1)
    create(:completion, user: client, kind: "meal", entity_id: snack.id, plan_id: plan.id)

    result = apply(day)

    expect(Meal.exists?(lunch.id)).to be(false)
    expect(meals_on(monday).map(&:type)).to eq(%w[snack breakfast dinner])
    expect(result.report[:kept]).to eq([ { type: "meal", id: snack.id, date: monday } ])
    expect(result.report[:conflicts].first[:meals].map { |m| [ m[:id], m[:completed] ] })
      .to eq([ [ lunch.id, false ], [ snack.id, true ] ])
  end

  describe "a meal block" do
    let(:meal) { recipe_block(organization, "meal", [ { recipe: salmon } ], name: "Cena ligera") }
    let(:plan) { create(:nutrition_plan, user: client, starts_on: monday) }

    it "needs a meal type when its rows have none" do
      expect { apply(meal) }.to error_code("meal_type_required")
      expect { apply(meal, meal_type: "brunch") }.to error_code("invalid_meal_type")
    end

    it "in replace removes only the meals of the same type on that date" do
      breakfast = create(:meal, nutrition_plan: plan, day: 1, type: "breakfast")
      dinner = create(:meal, nutrition_plan: plan, day: 1, type: "dinner", position: 1)

      result = apply(meal, meal_type: "dinner")

      expect(Meal.exists?(breakfast.id)).to be(true)
      expect(Meal.exists?(dinner.id)).to be(false)
      expect(meals_on(monday).map { |m| [ m.type, m.recipe_id ] }).to eq([ [ "breakfast", breakfast.recipe_id ], [ "dinner", salmon.id ] ])
      expect(result.report[:conflicts].first[:meals].map { |m| m[:id] }).to eq([ dinner.id ])
    end

    it "uses the rows' own type when the request gives none" do
      typed = recipe_block(organization, "meal", [ { recipe: oats, meal_type: "snack" } ])

      apply(typed)

      expect(meals_on(monday).map(&:type)).to eq([ "snack" ])
    end

    it "in append adds after the date's meals" do
      create(:meal, nutrition_plan: plan, day: 1, type: "dinner")

      apply(meal, meal_type: "dinner", mode: "append")

      expect(meals_on(monday).map { |m| [ m.position, m.recipe_id ] }.last).to eq([ 1, salmon.id ])
      expect(meals_on(monday).size).to eq(2)
    end
  end

  describe "allergens and diets" do
    before { create(:profile, user: client, allergies: %w[marisco], diet_prefs: %w[vegetarian]) }

    it "refuses a recipe with an allergen the client declared (422), writing nothing" do
      with_allergen(salmon, "marisco")

      expect { apply(day) }.to raise_error(Calendar::Error) { |error|
        expect(error.code).to eq("allergen_conflict")
        expect(error.details[:blocked]).to contain_exactly(include(recipe_id: salmon.id, allergens: %w[marisco]))
        expect(error.message).to include("Salmón")
      }
      expect([ Meal.count, CalendarOperation.count ]).to eq([ 0, 0 ])
    end

    it "lists the allergen conflict in a dry run instead" do
      with_allergen(salmon, "marisco")

      result = apply(day, dry_run: true)

      expect(result.report[:blocked]).to contain_exactly(include(code: "allergen_conflict", recipe_name: "Salmón"))
      expect(Meal.count).to eq(0)
    end

    it "warns about a recipe that misses the client's diet, and applies it anyway" do
      result = apply(day)

      expect(result.report[:warnings]).to contain_exactly(include(code: "diet_mismatch", recipe_id: salmon.id,
                                                                  diet_prefs: %w[vegetarian]))
      expect(Meal.count).to eq(2)
    end
  end

  describe "targets of a new nutrition plan" do
    it "copies the client's latest plan with targets" do
      create(:nutrition_plan, user: client, starts_on: monday - 21, week: 1, target_kcal: 1800, protein: 120)
      create(:nutrition_plan, user: client, starts_on: monday - 14, week: 2, target_kcal: 2100, protein: 150, carbs: 200, fat: 70)

      apply(day, starts_on: monday + 7)

      expect(NutritionPlan.find_by!(user_id: client.id, week: 3).slice(:target_kcal, :protein, :carbs, :fat).values)
        .to eq([ 2100, 150.0, 200.0, 70.0 ])
    end

    it "uses the engine's targets for the profile when there is no plan" do
      create(:profile, user: client)

      apply(day)

      plan = NutritionPlan.find_by!(user_id: client.id)
      expect(plan.target_kcal).to be_between(1200, 5000)
      expect([ plan.protein, plan.carbs, plan.fat ]).to all(be_positive)
    end

    it "leaves them empty without a plan or a complete profile" do
      create(:profile, user: client, weight: nil)

      apply(day)

      expect(NutritionPlan.find_by!(user_id: client.id).slice(:target_kcal, :protein, :carbs, :fat).values.compact).to eq([])
    end
  end
end
