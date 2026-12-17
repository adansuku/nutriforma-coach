# frozen_string_literal: true

require "rails_helper"

# NUTRI-045: per-serving macros of a recipe from its foods (pure Ruby).
RSpec.describe Nutrition::RecipeMacros do
  def ingredient(quantity_g, kcal: 0, protein: 0, carbs: 0, fat: 0, fiber: 0)
    { kcal_100g: kcal, protein_100g: protein, carbs_100g: carbs, fat_100g: fat,
      fiber_100g: fiber, quantity_g: quantity_g }
  end

  def macros(base_servings: 1, ingredients: [])
    described_class.new(base_servings: base_servings, ingredients: ingredients).call
  end

  let(:rice) { ingredient(200, kcal: 130, protein: 2.7, carbs: 28.0, fat: 0.3, fiber: 0.4) }
  let(:chicken) { ingredient(150, kcal: 165, protein: 31.0, carbs: 0.0, fat: 3.6, fiber: 0.0) }

  it "scales one ingredient's per-100 g values by its quantity" do
    result = macros(ingredients: [ rice ])

    expect(result.to_h).to eq(kcal: 260, protein: 5.4, carbs: 56.0, fat: 0.6, fiber_g: 0.8)
  end

  it "sums every ingredient" do
    result = macros(ingredients: [ rice, chicken ])

    # rice 260 kcal + chicken 247.5 kcal = 507.5 → 508
    expect(result.to_h).to eq(kcal: 508, protein: 51.9, carbs: 56.0, fat: 6.0, fiber_g: 0.8)
  end

  it "divides the total by the base servings" do
    result = macros(base_servings: 2, ingredients: [ rice, chicken ])

    # 507.5 / 2 = 253.75 → 254; protein 51.9 / 2 = 25.95 → 26.0 (rounds half up)
    expect(result.to_h).to eq(kcal: 254, protein: 26.0, carbs: 28.0, fat: 3.0, fiber_g: 0.4)
  end

  it "rounds kcal to an integer and grams to one decimal" do
    result = macros(base_servings: 3, ingredients: [ ingredient(100, kcal: 100, protein: 10, carbs: 10, fat: 10, fiber: 10) ])

    expect(result.kcal).to eq(33)
    expect(result.kcal).to be_an(Integer)
    expect(result.protein).to eq(3.3)
    expect(result.fiber_g).to eq(3.3)
  end

  it "counts nil food values as 0" do
    result = macros(ingredients: [ ingredient(100, kcal: nil, protein: 10, carbs: nil, fat: nil, fiber: nil) ])

    expect(result.to_h).to eq(kcal: 0, protein: 10.0, carbs: 0.0, fat: 0.0, fiber_g: 0.0)
  end

  it "counts an ingredient without quantity as 0" do
    result = macros(ingredients: [ rice, ingredient(nil, kcal: 900, protein: 50) ])

    expect(result.to_h).to eq(kcal: 260, protein: 5.4, carbs: 56.0, fat: 0.6, fiber_g: 0.8)
  end

  it "ignores missing keys in an ingredient" do
    result = macros(ingredients: [ { kcal_100g: 200, quantity_g: 50 } ])

    expect(result.to_h).to eq(kcal: 100, protein: 0.0, carbs: 0.0, fat: 0.0, fiber_g: 0.0)
  end

  it "returns zeros for a recipe without ingredients" do
    expect(macros(ingredients: []).to_h).to eq(kcal: 0, protein: 0.0, carbs: 0.0, fat: 0.0, fiber_g: 0.0)
    expect(macros(ingredients: nil).to_h).to eq(kcal: 0, protein: 0.0, carbs: 0.0, fat: 0.0, fiber_g: 0.0)
  end

  it "accepts fractional quantities and servings" do
    result = macros(base_servings: 1.5, ingredients: [ ingredient(37.5, kcal: 400, protein: 12) ])

    # 400 × 0.375 = 150 / 1.5 = 100; 12 × 0.375 = 4.5 / 1.5 = 3.0
    expect(result.to_h).to include(kcal: 100, protein: 3.0)
  end

  it "rejects zero, negative or missing base servings" do
    [ 0, -1, nil ].each do |servings|
      expect { macros(base_servings: servings) }.to raise_error(ArgumentError)
    end
  end

  it "has no Rails dependency" do
    source = File.read(Rails.root.join("app/domain/nutrition/recipe_macros.rb"))

    expect(source).not_to match(/ActiveRecord|Rails\.|ApplicationRecord/)
  end
end
