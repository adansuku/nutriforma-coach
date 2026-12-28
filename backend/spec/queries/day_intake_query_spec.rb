# frozen_string_literal: true

require "rails_helper"

RSpec.describe DayIntakeQuery do
  let(:user) { create(:user) }
  let(:plan) { create(:nutrition_plan, user: user, target_kcal: 2350, protein: 160.0, carbs: 260.0, fat: 70.0) }
  let(:recipe) { create(:recipe, kcal: 450, protein: 25.0, carbs: 55.0, fat: 12.0) }

  def complete(meal, owner: user)
    create(:completion, user: owner, kind: "meal", entity_id: meal.id, plan_id: plan.id, day: meal.day)
  end

  it "only sums the completed meals of the requested day" do
    complete(create(:meal, nutrition_plan: plan, day: 1, recipe: recipe))
    create(:meal, nutrition_plan: plan, day: 1, recipe: create(:recipe, kcal: 900)) # pending
    complete(create(:meal, nutrition_plan: plan, day: 2, recipe: create(:recipe, kcal: 700)))

    expect(described_class.new(plan).for_day(1)).to eq(
      day: 1,
      consumed: { kcal: 450, protein: 25.0, carbs: 55.0, fat: 12.0 },
      target: { kcal: 2350, protein: 160.0, carbs: 260.0, fat: 70.0 }
    )
  end

  it "multiplies by servings and treats nil servings as one" do
    complete(create(:meal, nutrition_plan: plan, day: 1, recipe: recipe, servings: 1.5))
    complete(create(:meal, nutrition_plan: plan, day: 1, recipe: recipe, servings: nil))

    expect(described_class.new(plan).for_day(1)[:consumed]).to eq(kcal: 1125, protein: 62.5, carbs: 137.5, fat: 30.0)
  end

  it "ignores another user's events on the same meal" do
    meal = create(:meal, nutrition_plan: plan, day: 1, recipe: recipe)
    complete(meal, owner: create(:user))

    expect(described_class.new(plan).for_day(1)[:consumed][:kcal]).to eq(0)
  end

  it "follows the current recipe of the meal, not the snapshot taken at mark time" do
    meal = create(:meal, nutrition_plan: plan, day: 1, recipe: recipe)
    ToggleCompletion.new(user, record: meal, completed: true).call
    meal.update!(recipe: create(:recipe, kcal: 300, protein: 20.0, carbs: 30.0, fat: 10.0))

    expect(described_class.new(plan).for_day(1)[:consumed]).to eq(kcal: 300, protein: 20.0, carbs: 30.0, fat: 10.0)
    expect(user.completions.sole.kcal).to eq(450)
  end

  it "lists every meal day sorted, skipping meals without a day" do
    create(:meal, nutrition_plan: plan, day: 3, recipe: recipe)
    create(:meal, nutrition_plan: plan, day: 1, recipe: recipe)
    create(:meal, nutrition_plan: plan, day: nil, recipe: recipe)

    expect(described_class.new(plan).all.map { |d| d[:day] }).to eq([ 1, 3 ])
  end

  it "returns an empty list for a plan without meals" do
    expect(described_class.new(plan).all).to eq([])
  end
end
