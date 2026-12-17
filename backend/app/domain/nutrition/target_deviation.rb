# frozen_string_literal: true

module Nutrition
  # How far a nutrition block's totals are from its target (NUTRI-052).
  # Pure Ruby.
  #
  #   call(actual:, target:) → { key => { actual:, target:, diff:, percent:, level: } }
  #     only for the keys the target sets (kcal, protein, carbs, fat), in
  #     that order. `actual` are rounded totals (Nutrition::BlockTotals);
  #     diff = actual - target (kcal an integer, grams one decimal); percent =
  #     diff / target × 100 to one decimal (nil for a zero target); level
  #     :ok when |percent| <= OK_PERCENT, :warn up to WARN_PERCENT, :off
  #     beyond (a zero target: :ok only when the actual is zero too).
  #
  # PROVISIONAL bands (±5 % / ±10 %), pending validation by the expert.
  module TargetDeviation
    OK_PERCENT = 5
    WARN_PERCENT = 10

    module_function

    def call(actual:, target:)
      target = target.to_h.transform_keys(&:to_s)
      BlockTarget::KEYS.each_with_object({}) do |key, result|
        goal = target[key]
        next unless goal.is_a?(Numeric)

        value = actual.to_h.transform_keys(&:to_s).fetch(key, 0) || 0
        result[key.to_sym] = entry(key, value, goal)
      end
    end

    def entry(key, value, goal)
      diff = key == "kcal" ? (value - goal).round : (value - goal).to_f.round(1)
      percent = goal.zero? ? nil : (diff * 100.0 / goal).round(1)
      { actual: value, target: goal, diff: diff, percent: percent, level: level(percent, diff) }
    end

    def level(percent, diff)
      return diff.zero? ? :ok : :off if percent.nil?
      return :ok if percent.abs <= OK_PERCENT

      percent.abs <= WARN_PERCENT ? :warn : :off
    end
  end
end
