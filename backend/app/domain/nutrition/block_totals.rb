# frozen_string_literal: true

module Nutrition
  # kcal and macro totals of a nutrition block (NUTRI-047). Pure Ruby: each
  # row is a Hash with
  #   id, servings, meal_type, time,
  #   macros: { kcal:, protein:, carbs:, fat:, fiber_g: } (per serving)
  # A missing value counts as 0; a recipe without `kcal` makes the result
  # incomplete. Sums stay unrounded (`raw`) and are rounded only at the
  # edge: kcal to an integer, grams to one decimal.
  #
  #   totals     → the block's rounded totals
  #   row_totals → { row id => rounded totals of the row }
  #   meals      → rows grouped by meal_type in order of first appearance:
  #                [{ meal_type:, time:, recipe_row_ids:, totals: }]
  #   week(days) → a week from its days' BlockTotals: summed totals, the
  #                daily average over the days present (nil with none),
  #                days_count and complete
  #   row(...)   → the input row of a recipe responding to the KEYS: the one
  #                mapping shared by saved rows (Blocks::NutritionQuery) and
  #                editor drafts (Blocks::DraftNutrition, NUTRI-052)
  class BlockTotals
    KEYS = %i[kcal protein carbs fat fiber_g].freeze
    ZERO = KEYS.index_with { 0.0 }.freeze

    def self.round(sums)
      { kcal: sums[:kcal].round }.merge(KEYS.drop(1).to_h { |key| [ key, sums[key].round(1) ] })
    end

    def self.add(sums)
      sums.reduce(ZERO) { |total, part| total.merge(part) { |_key, a, b| a + b } }
    end

    def self.row(id:, servings:, meal_type:, time:, recipe:)
      { id: id, servings: servings, meal_type: meal_type, time: time,
        macros: KEYS.index_with { |key| recipe.public_send(key) } }
    end

    def self.week(days)
      raw = add(days.map(&:raw))
      count = days.size
      { totals: round(raw), daily_average: count.zero? ? nil : round(raw.transform_values { |sum| sum / count }),
        days_count: count, complete: days.all?(&:complete?) }
    end

    def initialize(rows)
      @rows = Array(rows)
    end

    def raw
      @raw ||= self.class.add(@rows.map { |row| row_raw(row) })
    end

    def totals
      self.class.round(raw)
    end

    def complete?
      @rows.none? { |row| row.dig(:macros, :kcal).nil? }
    end

    def row_totals
      @rows.to_h { |row| [ row[:id], self.class.round(row_raw(row)) ] }
    end

    def meals
      @rows.group_by { |row| row[:meal_type] }.map do |meal_type, rows|
        { meal_type: meal_type, time: rows.filter_map { |row| row[:time] }.first,
          recipe_row_ids: rows.map { |row| row[:id] },
          totals: self.class.round(self.class.add(rows.map { |row| row_raw(row) })) }
      end
    end

    private

    def row_raw(row)
      servings = row[:servings].to_f
      KEYS.index_with { |key| row.fetch(:macros, {})[key].to_f * servings }
    end
  end
end
