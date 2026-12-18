# frozen_string_literal: true

module Ai
  # Validation of each item of an AI answer (NUTRI-055). No database access:
  # callers pass the facts (allowed metrics, candidate foods) as data. Each
  # validator answers an Outcome: the attributes to save, the recipe
  # ingredients and the rejection reasons (codes under `ai.rejection_reasons`).
  module Validators
    Outcome = Data.define(:attributes, :ingredients, :reasons) do
      def valid?
        reasons.empty?
      end
    end

    NAME_RANGE = (1..120)

    def self.text(value)
      value.is_a?(String) ? value.strip : nil
    end

    def self.name_ok?(name)
      !name.nil? && NAME_RANGE.cover?(name.length)
    end

    def self.integer_in?(value, range)
      value.is_a?(Integer) && range.cover?(value)
    end
  end
end
