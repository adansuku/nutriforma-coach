# frozen_string_literal: true

module Nutrition
  # The nutrition target of a meal, day or week block (NUTRI-052):
  # { "kcal" => Integer, "protein" => Float, "carbs" => Float, "fat" => Float },
  # every key optional. Pure Ruby.
  #
  #   normalize(value) → string keys in KEYS order (unknown keys kept last so
  #                      they can be reported); blank values dropped; numeric
  #                      strings cast (kcal to Integer, grams to Float rounded
  #                      to one decimal); an empty hash becomes nil. Anything
  #                      that can't be read is returned untouched for `errors`.
  #   errors(value)    → [[error, options], ...] for an invalid target, [] when
  #                      valid (nil is valid: no target).
  #   scale(target, kcal) → the target of a block scaled to `kcal`: kcal set,
  #                      macro targets scaled by kcal / old kcal (dropped when
  #                      there was no kcal target).
  #
  # Ranges are PROVISIONAL: kcal as Blocks::ScaleBlock::TARGET_RANGE.
  module BlockTarget
    KCAL_RANGE = (100..10_000)
    GRAMS_RANGE = (0..1_000)
    MACROS = %w[protein carbs fat].freeze
    KEYS = [ "kcal", *MACROS ].freeze

    module_function

    def normalize(value)
      return value unless value.is_a?(Hash)

      cleaned = value.to_h { |key, entry| [ key.to_s, cast(key.to_s, entry) ] }
                     .reject { |_key, entry| entry.nil? || (entry.is_a?(String) && entry.strip.empty?) }
      cleaned = cleaned.slice(*KEYS).merge(cleaned.except(*KEYS))
      cleaned.empty? ? nil : cleaned
    end

    def errors(value)
      return [] if value.nil?
      return [ [ :invalid, {} ] ] unless value.is_a?(Hash)

      value = value.transform_keys(&:to_s)
      unknown = value.keys - KEYS
      list = []
      list << [ :unknown_keys, { value: unknown.join(", ") } ] if unknown.any?
      list << [ :kcal_out_of_range, range_options(KCAL_RANGE) ] if value.key?("kcal") && !valid_kcal?(value["kcal"])
      if (MACROS & value.keys).any? { |key| !valid_grams?(value[key]) }
        list << [ :grams_out_of_range, range_options(GRAMS_RANGE) ]
      end
      list
    end

    def scale(target, kcal)
      target = (target || {}).to_h.transform_keys(&:to_s)
      old = target["kcal"]
      return { "kcal" => kcal } unless old.is_a?(Numeric) && old.positive?

      MACROS.each_with_object({ "kcal" => kcal }) do |key, scaled|
        scaled[key] = (target[key] * kcal / old.to_f).round(1) if target[key].is_a?(Numeric)
      end
    end

    # A whole number (or a numeric string of one) for kcal; any number for grams.
    def cast(key, entry)
      return entry unless KEYS.include?(key) && (entry.is_a?(String) || entry.is_a?(Numeric))
      return cast_kcal(entry) if key == "kcal"

      number = entry.is_a?(Numeric) ? entry : Float(entry.strip, exception: false)
      number&.to_f&.finite? ? number.to_f.round(1) : entry
    end

    def cast_kcal(entry)
      number = entry.is_a?(Numeric) ? entry : Float(entry.strip, exception: false)
      number && number.finite? && number == number.to_i ? number.to_i : entry
    end

    def valid_kcal?(entry)
      entry.is_a?(Integer) && KCAL_RANGE.cover?(entry)
    end

    def valid_grams?(entry)
      entry.is_a?(Numeric) && entry.to_f.finite? && GRAMS_RANGE.cover?(entry)
    end

    def range_options(range)
      { min: range.min, max: range.max }
    end
  end
end
