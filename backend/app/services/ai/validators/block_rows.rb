# frozen_string_literal: true

module Ai
  module Validators
    # Hard rules of one row of an AI block plan (NUTRI-056). Pure Ruby. A row
    # breaking any is dropped; its reasons (codes under
    # `ai.rejection_reasons`) go to the generation's `rejected`:
    #   unknown_item          `item` is neither a candidate id nor a valid new ref
    #   injury                exercise of a muscle group the injuries exclude (R11)
    #   allergen / diet       recipe with a forbidden allergen / off the diet
    #   invalid_prescription  a value out of PRESCRIPTION / TEXTS / servings /
    #                         meal_type / time
    #   red_line              clinical red line in the row's texts
    # → { item:, new:, name:, attributes: } or { name:, reasons: }.
    # PROVISIONAL ranges (NUTRI-056 spec).
    class BlockRows
      PRESCRIPTION = { "sets" => (1..10), "rest_seconds" => (0..600), "duration_seconds" => (1..14_400),
                       "distance_m" => (1..100_000), "rounds" => (1..100) }.freeze
      TEXTS = { "reps" => 30, "intensity" => 60, "notes" => 1000 }.freeze
      SERVINGS_RANGE = (0.25..10)

      def initialize(facts, new_items)
        @facts = facts
        @new_items = new_items
      end

      def exercise(row)
        target = resolve(row, @facts.exercises)
        reasons = target ? [] : [ "unknown_item" ]
        reasons << "injury" if target && !target[:new] && excluded?(@facts.exercises[target[:item]]["muscle_group"])
        reasons.concat(prescription_reasons(row))
        outcome(target, row, reasons, (PRESCRIPTION.keys + TEXTS.keys).to_h { |key| [ key.to_sym, row[key] ] })
      end

      def meal(row)
        target = resolve(row, @facts.recipes)
        reasons = target ? [] : [ "unknown_item" ]
        reasons.concat(recipe_reasons(@facts.recipes[target[:item]])) if target && !target[:new]
        reasons << "invalid_prescription" unless meal_values_ok?(row)
        outcome(target, row, reasons, servings: row["servings"], meal_type: row["meal_type"], time: row["time"])
      end

      private

      # { item:, new:, name: } for a candidate id or a valid new ref, else nil.
      def resolve(row, candidates)
        ref = BlockPlan.ref(row["item"])
        return { item: ref, new: false, name: candidates[ref]["name"] } if candidates.key?(ref)

        { item: ref, new: true, name: @new_items.valid[ref][:name] } if @new_items.valid.key?(ref)
      end

      def outcome(target, row, reasons, attributes)
        name = target&.dig(:name) || @new_items.rejected_names[BlockPlan.ref(row["item"])] || row["item"].to_s
        return { name: name, reasons: reasons.uniq } if reasons.any?

        target.merge(attributes: attributes)
      end

      def excluded?(muscle_group)
        @facts.excluded_groups.include?(muscle_group.to_s.downcase)
      end

      def prescription_reasons(row)
        reasons = []
        reasons << "invalid_prescription" unless PRESCRIPTION.all? { |key, range| row[key].nil? || Validators.integer_in?(row[key], range) }
        reasons << "invalid_prescription" unless TEXTS.all? { |key, max| row[key].nil? || (row[key].is_a?(String) && row[key].length <= max) }
        reasons << "red_line" if RedLines.violates?(*TEXTS.keys.map { |key| row[key] if row[key].is_a?(String) })
        reasons
      end

      def recipe_reasons(recipe)
        reasons = []
        reasons << "allergen" if (Array(recipe["allergens"]) & @facts.forbidden_allergens).any?
        candidate = Struct.new(:tags, :allergens).new(Array(recipe["tags"]), [])
        reasons << "diet" unless Rules::RecipeFilter.new(diet_prefs: @facts.diet).eligible?(candidate)
        reasons
      end

      def meal_values_ok?(row)
        servings = row["servings"]
        servings.is_a?(Numeric) && SERVINGS_RANGE.cover?(servings) && ::Meal::TYPES.include?(row["meal_type"]) &&
          (row["time"].nil? || (row["time"].is_a?(String) && ::Meal::TIME_FORMAT.match?(row["time"])))
      end
    end
  end
end
