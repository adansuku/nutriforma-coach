# frozen_string_literal: true

module Ai
  module Validators
    # The new library items of an AI block plan (NUTRI-056): `new_exercises`
    # of a training plan or `new_recipes` of a nutrition plan, each with a
    # `ref` the rows use as `item`. Every one goes through the NUTRI-055
    # validator (Validators::Exercise / Validators::Recipe, a recipe tagged
    # with the diet and its meal_type); a new exercise of a muscle group the
    # injuries exclude is rejected too (`injury`). At most LIMIT; the rest
    # are rejected (`too_many_new_items`). Pure Ruby.
    #
    # → { ref => { outcome:, name: } } for the valid ones, plus
    #   `rejected_names` { ref => name } (rows pointing at them are dropped).
    class BlockNewItems
      LIMIT = 5

      attr_reader :valid, :rejected_names

      def initialize(facts, rejected)
        @facts = facts
        @rejected = rejected
        @valid = {}
        @rejected_names = {}
      end

      def call(items)
        Array(items).each_with_index do |item, index|
          ref = BlockPlan.ref(item.is_a?(Hash) ? item["ref"] : nil)
          outcome = validate(item)
          name = outcome.attributes[:name]
          reasons = outcome.reasons + extra_reasons(ref, outcome, index)
          reasons.empty? ? @valid[ref] = { outcome: outcome, name: name } : reject(ref, name, reasons)
        end
        self
      end

      private

      def validate(item)
        return @facts.exercise_validator.call(item) if @facts.training?

        @facts.recipe_validator.call(item.is_a?(Hash) ? item["meal_type"] : nil).call(item)
      end

      def extra_reasons(ref, outcome, index)
        reasons = []
        reasons << "invalid_item" if ref.nil? || @valid.key?(ref) || @rejected_names.key?(ref)
        reasons << "injury" if @facts.training? && excluded?(outcome.attributes[:muscle_group])
        reasons << "too_many_new_items" if index >= LIMIT
        reasons
      end

      def excluded?(muscle_group)
        @facts.excluded_groups.include?(muscle_group.to_s.downcase)
      end

      def reject(ref, name, reasons)
        @rejected_names[ref] = name if ref
        @rejected << { "index" => @rejected.size, "name" => name, "reasons" => reasons.uniq }
      end
    end
  end
end
