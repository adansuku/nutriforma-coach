# frozen_string_literal: true

module Blocks
  # Replaces a meal or nutrition day block's recipes (NUTRI-047) with
  # `[{ recipe_id:, servings:, meal_type:, time:, notes: }, ...]`. The array
  # order is the order: `position` is renumbered 0..n-1. A missing
  # `servings` is 1. Every recipe must be in the organization's library
  # (published global or its own); otherwise, or with a malformed list,
  # raises ActiveRecord::RecordInvalid on the block (`recipes` error). Row
  # validations (servings, meal_type, time) raise on the row. Runs inside
  # Blocks::SaveBlock's transaction.
  class ReplaceRecipes
    COLUMNS = %i[servings meal_type time notes].freeze

    def initialize(block, rows)
      @block = block
      @rows = rows
    end

    def call
      fail_with(:invalid_list) unless well_formed?
      recipes = Recipe.library_for(@block.organization).where(id: recipe_ids).index_by(&:id)
      fail_with(:outside_library) unless (recipe_ids - recipes.keys).empty?

      BlockRecipe.where(block_id: @block.id).delete_all
      rows.each_with_index do |row, index|
        BlockRecipe.create!(row.slice(*COLUMNS).compact.merge(block: @block, position: index,
                                                              recipe: recipes.fetch(row[:recipe_id])))
      end
      @block.block_recipes.reset
    end

    private

    def well_formed?
      @rows.is_a?(Array) && @rows.all? { |row| row.is_a?(Hash) && row.with_indifferent_access[:recipe_id].present? }
    end

    def rows
      @normalized ||= @rows.map do |row|
        row.with_indifferent_access.tap { |r| r[:recipe_id] = r[:recipe_id].to_s.downcase }
      end
    end

    def recipe_ids
      rows.map { |row| row[:recipe_id] }.uniq
    end

    def fail_with(error)
      @block.errors.add(:recipes, error)
      raise ActiveRecord::RecordInvalid, @block
    end
  end
end
