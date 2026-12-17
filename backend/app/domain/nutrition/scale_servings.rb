# frozen_string_literal: true

module Nutrition
  # Scales a nutrition block's servings to a kcal target (NUTRI-047). Pure
  # Ruby. factor = target_kcal / current_kcal (current unrounded); each
  # serving × factor is rounded to 0.01 with a floor of 0.01, so the scaled
  # total lands within ±2 % of the target for any realistic block.
  # current_kcal ≤ 0 (an empty block, or recipes without kcal) raises NoKcal:
  # there is nothing to scale.
  #
  #   ScaleServings.call(servings: [1.0, 2.0], current_kcal: 2400, target_kcal: 2000)
  #   # => [0.83, 1.67]
  module ScaleServings
    STEP_DECIMALS = 2
    MIN_SERVINGS = 0.01

    class NoKcal < StandardError; end

    module_function

    def call(servings:, current_kcal:, target_kcal:)
      raise NoKcal, "the block has no kcal to scale" unless current_kcal.to_f.positive?

      factor = target_kcal.to_f / current_kcal.to_f
      servings.map { |value| [ (value.to_f * factor).round(STEP_DECIMALS), MIN_SERVINGS ].max }
    end
  end
end
