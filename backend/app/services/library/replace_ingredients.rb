# frozen_string_literal: true

module Library
  # Replaces a private recipe's ingredients (NUTRI-045) with
  # `[{ food_id:, quantity_g:, note: }, ...]`. Every food must be in the
  # recipe organization's library (published global or its own); otherwise,
  # or when the list is malformed, raises ActiveRecord::RecordInvalid on the
  # recipe with a `foods` error. Runs inside the caller's transaction and
  # does not recompute macros (Library::SaveItem does).
  class ReplaceIngredients
    def initialize(recipe, ingredients)
      @recipe = recipe
      @ingredients = ingredients
    end

    def call
      fail_with(:invalid_list) unless well_formed?
      foods = Food.library_for(@recipe.organization).where(id: food_ids).index_by(&:id)
      fail_with(:outside_library) unless (food_ids - foods.keys).empty?

      RecipeFood.where(recipe_id: @recipe.id).delete_all
      rows.each do |row|
        RecipeFood.create!(recipe: @recipe, food: foods.fetch(row[:food_id]),
                           quantity_g: row[:quantity_g], note: row[:note])
      end
      @recipe.recipe_foods.reset
    end

    private

    def well_formed?
      @ingredients.is_a?(Array) && @ingredients.all? { |row| row.is_a?(Hash) && row.with_indifferent_access[:food_id].present? }
    end

    def rows
      @rows ||= @ingredients.map { |row| row.with_indifferent_access.tap { |r| r[:food_id] = r[:food_id].to_s.downcase } }
    end

    def food_ids
      rows.map { |row| row[:food_id] }.uniq
    end

    def fail_with(error)
      @recipe.errors.add(:foods, error)
      raise ActiveRecord::RecordInvalid, @recipe
    end
  end
end
