# frozen_string_literal: true

module Calendar
  # A meal to write on a date (NUTRI-048): the Meal columns it brings
  # (recipe_id, servings, type, time, notes, source_block_id). Calendar::Writer
  # adds the plan, day, position, origin and operation.
  MealDraft = Data.define(:date, :attributes) do
    def type
      attributes[:type]
    end
  end
end
