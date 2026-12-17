# frozen_string_literal: true

module Blocks
  # Reads one row of an editor's unsaved nutrition block (NUTRI-052) for
  # Blocks::DraftNutrition, with the defaults Blocks::SaveBlock would apply.
  # Rows are plain hashes (string or symbol keys); anything unreadable
  # returns nil and the row is ignored.
  #
  #   recipe_row(row, index) → { key:, recipe_id:, servings:, meal_type:, time:, notes: }
  #     `key` is the client's row id (default: the row's index); blank
  #     servings is 1 (as a saved row), a non-number or <= 0 is ignored; an
  #     unknown meal_type or a time that isn't "HH:MM" becomes nil.
  #   slot(slot) → [day_offset, child_block_id] with day_offset in 0..6
  module DraftInput
    UUID = /\A\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\z/
    WEEK_DAYS = (0..6)

    module_function

    def recipe_row(row, index)
      return unless row.is_a?(Hash)

      row = row.with_indifferent_access
      recipe_id = uuid(row[:recipe_id])
      servings = servings(row[:servings])
      return unless recipe_id && servings

      { key: row[:key].presence || index, recipe_id: recipe_id, servings: servings,
        meal_type: row[:meal_type].to_s.strip.presence_in(Meal::TYPES), time: time(row[:time]), notes: row[:notes] }
    end

    def slot(slot)
      return unless slot.is_a?(Hash)

      slot = slot.with_indifferent_access
      day = Integer(slot[:day_offset].to_s, 10, exception: false)
      id = uuid(slot[:child_block_id])
      [ day, id ] if id && WEEK_DAYS.cover?(day)
    end

    def uuid(value)
      value = value.to_s.strip.downcase
      value if value.match?(UUID)
    end

    def servings(value)
      return 1.0 if value.nil? || (value.is_a?(String) && value.strip.empty?)

      number = value.is_a?(Numeric) ? value.to_f : Float(value.to_s.strip, exception: false)
      number if number&.finite? && number.positive?
    end

    def time(value)
      value = value.to_s.strip
      value if value.match?(Meal::TIME_FORMAT)
    end
  end
end
