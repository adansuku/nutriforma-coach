# frozen_string_literal: true

module Blocks
  # Copies a block into an organization (NUTRI-046): one of its own or a
  # published global template (NUTRI-114); anything else raises
  # ActiveRecord::RecordNotFound. The copy is a `draft` created by the user,
  # version 1, `source` "manual", with a pointer to the original
  # (`copied_from_id`); name, kind, sport, session_type, description, tags
  # and target are kept, and its exercises and recipes (NUTRI-047) copied.
  #   - own block: shallow, its slots point to the same child blocks;
  #   - global template: deep, every distinct child is copied too, once
  #     (a slot never crosses organizations), so all the blocks of the copy
  #     belong to the organization.
  #     Its sessions lose the description: it is written for the coach, and
  #     the description of an own session is what the athlete reads as the
  #     coach's notes (Calendar::BlockCopy).
  # `recipe_servings` ({ source row id => servings }) overrides the copied
  # servings (Blocks::ScaleBlock).
  # Raises ActiveRecord::RecordInvalid; nothing is saved on error.
  class DuplicateBlock
    ROW_EXCLUDED = %w[id block_id parent_block_id created_at updated_at].freeze

    def self.call(block, organization:, user:, recipe_servings: {})
      new(block, organization: organization, user: user, recipe_servings: recipe_servings).call
    end

    def initialize(block, organization:, user:, recipe_servings: {})
      @source = block
      @organization = organization
      @user = user
      @recipe_servings = recipe_servings
      @copies = {}
    end

    def call
      raise ActiveRecord::RecordNotFound unless @source.in_library_of?(@organization)

      ActiveRecord::Base.transaction { copy_block(@source) }
    end

    private

    def copy_block(source)
      copy = source.dup
      copy.assign_attributes(organization: @organization, created_by: @user, copied_from_id: source.id, status: "draft",
                             source: "manual", source_session_id: nil, catalog_key: nil, version: 1)
      copy.description = nil if source.global? && source.session?
      copy.save!
      @copies[source.id] = copy
      copy_rows(source, copy)
      copy
    end

    def copy_rows(source, copy)
      source.block_exercises.each { |row| BlockExercise.create!(copied(row).merge(block: copy)) }
      source.block_recipes.each do |row|
        BlockRecipe.create!(copied(row).merge(block: copy, servings: @recipe_servings.fetch(row.id, row.servings)))
      end
      source.slots.includes(:child_block).each do |slot|
        BlockSlot.create!(copied(slot).except("child_block_id").merge(parent_block: copy, child_block: child_for(slot.child_block)))
      end
    end

    def child_for(child)
      return child unless @source.global?

      @copies[child.id] || copy_block(child)
    end

    def copied(row)
      row.attributes.except(*ROW_EXCLUDED)
    end
  end
end
