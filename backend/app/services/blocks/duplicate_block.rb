# frozen_string_literal: true

module Blocks
  # Copies a block within its organization (NUTRI-046). The copy is a
  # `draft` created by the user, version 1, `source` "manual", with a
  # pointer to the original (`copied_from_id`); name, kind, sport,
  # session_type, description and tags are kept. The copy is shallow: its
  # exercises and recipes (NUTRI-047) are copied, and its slots point to the
  # same child blocks. `recipe_servings` ({ source row id => servings })
  # overrides the copied servings (Blocks::ScaleBlock).
  # Raises ActiveRecord::RecordInvalid; nothing is saved on error.
  class DuplicateBlock
    ROW_EXCLUDED = %w[id block_id parent_block_id created_at updated_at].freeze

    def self.call(block, user:, recipe_servings: {})
      new(block, user: user, recipe_servings: recipe_servings).call
    end

    def initialize(block, user:, recipe_servings: {})
      @source = block
      @user = user
      @recipe_servings = recipe_servings
    end

    def call
      copy = @source.dup
      copy.assign_attributes(created_by: @user, copied_from_id: @source.id, status: "draft", source: "manual",
                             source_session_id: nil, version: 1)
      ActiveRecord::Base.transaction do
        copy.save!
        @source.block_exercises.each { |row| BlockExercise.create!(copied(row).merge(block: copy)) }
        @source.block_recipes.each do |row|
          BlockRecipe.create!(copied(row).merge(block: copy, servings: @recipe_servings.fetch(row.id, row.servings)))
        end
        @source.slots.each { |slot| BlockSlot.create!(copied(slot).merge(parent_block: copy)) }
      end
      copy
    end

    private

    def copied(row)
      row.attributes.except(*ROW_EXCLUDED)
    end
  end
end
