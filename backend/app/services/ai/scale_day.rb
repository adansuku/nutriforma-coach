# frozen_string_literal: true

module Ai
  # The recipe rows of one AI nutrition day (NUTRI-056), with the servings
  # scaled to the brief's kcal: the backend, not the model, hits the target.
  # Servings × factor with Nutrition::ScaleServings (current kcal from the
  # recipes' per-serving kcal, as Nutrition::BlockTotals sums them), each
  # capped at BlockRecipe::MAX_SERVINGS (a day of a few low-kcal rows would
  # otherwise fail the whole save), then the day's total is checked: more
  # than TOLERANCE off the target, or no kcal to scale (recipes without
  # kcal), adds a `kcal_off_target` warning
  # { day, kcal, target }. Without a kcal target the model's servings stay.
  # → rows for Blocks::ReplaceRecipes and the warnings.
  class ScaleDay
    TOLERANCE = 0.05
    Result = Data.define(:rows, :warnings)

    def initialize(day, recipe_ids:, kcal:)
      @day = day
      @recipe_ids = recipe_ids
      @target = kcal
    end

    def call
      servings = @day[:rows].map { |row| row[:attributes][:servings] }
      servings, warnings = scale(servings) if @target
      rows = @day[:rows].each_with_index.map do |row, index|
        row[:attributes].slice(:meal_type, :time).merge(recipe_id: @recipe_ids[index], servings: servings[index])
      end
      Result.new(rows: rows, warnings: warnings || [])
    end

    private

    def scale(servings)
      scaled = Nutrition::ScaleServings.call(servings: servings, current_kcal: kcal_of(servings), target_kcal: @target)
                                       .map { |value| [ value, BlockRecipe::MAX_SERVINGS ].min }
      total = kcal_of(scaled)
      [ scaled, (total - @target).abs > @target * TOLERANCE ? [ warning(total) ] : [] ]
    rescue Nutrition::ScaleServings::NoKcal
      [ servings, [ warning(0) ] ]
    end

    def kcal_of(servings)
      servings.each_with_index.sum { |value, index| kcal_per_serving(@recipe_ids[index]) * value.to_f }
    end

    def kcal_per_serving(recipe_id)
      @kcal ||= Recipe.where(id: @recipe_ids.uniq).pluck(:id, :kcal).to_h
      @kcal[recipe_id].to_f
    end

    def warning(total)
      { "code" => "kcal_off_target", "params" => { "day" => @day[:name], "kcal" => total.round, "target" => @target } }
    end
  end
end
