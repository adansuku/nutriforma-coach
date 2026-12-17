# frozen_string_literal: true

require "rails_helper"

# NUTRI-047: kcal and macro totals of a nutrition block (pure Ruby, no DB).
RSpec.describe Nutrition::BlockTotals do
  def macros(kcal, protein = 0, carbs = 0, fat = 0, fiber_g = 0)
    { kcal: kcal, protein: protein, carbs: carbs, fat: fat, fiber_g: fiber_g }
  end

  def row(id, servings, macros, meal_type: nil, time: nil)
    { id: id, servings: servings, meal_type: meal_type, time: time, macros: macros }
  end

  let(:rows) do
    [
      row("a", 1, macros(400, 25, 40, 12, 8), meal_type: "breakfast", time: "08:00"),
      row("b", 1.5, macros(600, 40.33, 60, 20, 5), meal_type: "lunch", time: "14:00"),
      row("c", 0.5, macros(200, 10, 20, 5, 2), meal_type: "breakfast")
    ]
  end

  it "multiplies each row by its servings and sums the block" do
    totals = described_class.new(rows)

    expect(totals.totals).to eq(kcal: 1400, protein: 90.5, carbs: 140.0, fat: 44.5, fiber_g: 16.5)
    expect(totals.row_totals["b"]).to eq(kcal: 900, protein: 60.5, carbs: 90.0, fat: 30.0, fiber_g: 7.5)
    expect(totals).to be_complete
  end

  it "keeps sums unrounded and rounds only at the edge" do
    totals = described_class.new([ row("a", 1, macros(100.4, 0.04)), row("b", 1, macros(100.4, 0.04)) ])

    expect(totals.raw[:kcal]).to be_within(1e-9).of(200.8)
    expect(totals.totals).to include(kcal: 201, protein: 0.1)
  end

  it "groups rows into meals by meal_type in order of first appearance" do
    meals = described_class.new(rows).meals

    expect(meals).to eq([
      { meal_type: "breakfast", time: "08:00", recipe_row_ids: %w[a c],
        totals: { kcal: 500, protein: 30.0, carbs: 50.0, fat: 14.5, fiber_g: 9.0 } },
      { meal_type: "lunch", time: "14:00", recipe_row_ids: %w[b],
        totals: { kcal: 900, protein: 60.5, carbs: 90.0, fat: 30.0, fiber_g: 7.5 } }
    ])
  end

  it "counts a recipe without kcal as 0 and marks the block incomplete" do
    totals = described_class.new([ row("a", 2, macros(nil, 10)), row("b", 1, macros(300)) ])

    expect(totals.totals).to include(kcal: 300, protein: 20.0)
    expect(totals).not_to be_complete
  end

  it "treats missing macros as 0" do
    totals = described_class.new([ row("a", 1, { kcal: 100 }) ])

    expect(totals.totals).to eq(kcal: 100, protein: 0.0, carbs: 0.0, fat: 0.0, fiber_g: 0.0)
  end

  it "is zero and complete for an empty block" do
    totals = described_class.new([])

    expect(totals.totals).to eq(kcal: 0, protein: 0.0, carbs: 0.0, fat: 0.0, fiber_g: 0.0)
    expect(totals.meals).to eq([])
    expect(totals).to be_complete
  end

  describe ".week" do
    let(:day_a) { described_class.new([ row("a", 1, macros(2000, 100)) ]) }
    let(:day_b) { described_class.new([ row("b", 1, macros(2500, 151)) ]) }

    it "sums the days and averages over the days present, not over 7" do
      week = described_class.week([ day_a, day_b ])

      expect(week).to eq(totals: { kcal: 4500, protein: 251.0, carbs: 0.0, fat: 0.0, fiber_g: 0.0 },
                         daily_average: { kcal: 2250, protein: 125.5, carbs: 0.0, fat: 0.0, fiber_g: 0.0 },
                         days_count: 2, complete: true)
    end

    it "is incomplete when a day is" do
      incomplete = described_class.new([ row("c", 1, macros(nil)) ])

      expect(described_class.week([ day_a, incomplete ])[:complete]).to be(false)
    end

    it "has no daily average without days" do
      expect(described_class.week([])).to include(days_count: 0, daily_average: nil,
                                                  totals: a_hash_including(kcal: 0))
    end
  end
end
