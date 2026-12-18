# frozen_string_literal: true

module Blocks
  # Creates or updates an organization's block (NUTRI-046, nutrition kinds
  # NUTRI-047). Authorization happens before (LibraryItemPolicy). Everything
  # runs in one transaction; on any error nothing is saved.
  #
  #   - attributes: name, description, sport, session_type (training kinds
  #     only), tags, status, target (nutrition kinds only, NUTRI-052; nil
  #     clears it), allow_substitutions (NUTRI-054); `kind` only on create (any of Block::KINDS).
  #     Sending a different `kind` on update is a `kind` error.
  #   - exercises / recipes / slots: nil keeps the block's rows; an Array
  #     (even empty) replaces them, in array order
  #     (ReplaceExercises/ReplaceRecipes/ReplaceSlots). `exercises` on a
  #     nutrition block or `recipes` on a training block is an error.
  #   - create: the block belongs to the organization, `created_by` is the
  #     user, starts as `draft` and `source` is "manual" unless given.
  #   - update: reloads and locks the row, checks `expected_version` (optimistic lock)
  #     and increments `version` on every successful update.
  #
  # Errors, for the controller to map:
  #   ActiveRecord::RecordInvalid → 422 (the record is the block or the
  #     exercise/recipe/slot row; every message is i18n'd). Referenced
  #     exercises, recipes or child blocks out of reach are 422 too, never 404.
  #   Blocks::StaleVersion → 409.
  class SaveBlock
    ATTRIBUTES = %i[name description sport session_type tags status target allow_substitutions].freeze

    def self.create(organization:, user:, attributes:, exercises: nil, recipes: nil, slots: nil, source: "manual",
                    source_session_id: nil)
      attributes = attributes.to_h.symbolize_keys
      block = Block.new(organization: organization, created_by: user, kind: attributes[:kind], status: "draft",
                        source: source, source_session_id: source_session_id)
      new(block, attributes: attributes, exercises: exercises, recipes: recipes, slots: slots).call
    end

    def self.update(block, attributes:, exercises: nil, recipes: nil, slots: nil, expected_version: nil)
      new(block, attributes: attributes, exercises: exercises, recipes: recipes, slots: slots,
                 expected_version: expected_version).call
    end

    def initialize(block, attributes:, exercises:, slots:, recipes: nil, expected_version: nil)
      @block = block
      @attributes = attributes.to_h.symbolize_keys
      @exercises = exercises
      @recipes = recipes
      @slots = slots
      @expected_version = expected_version
    end

    def call
      ActiveRecord::Base.transaction do
        prepare_update if @block.persisted?
        check_rows_fit_kind
        @block.assign_attributes(@attributes.slice(*ATTRIBUTES))
        @block.save!
        ReplaceExercises.new(@block, @exercises).call unless @exercises.nil?
        ReplaceRecipes.new(@block, @recipes).call unless @recipes.nil?
        ReplaceSlots.new(@block, @slots).call unless @slots.nil?
        revalidate_exercises if @exercises.nil? && @block.saved_change_to_sport?
      end
      @block
    end

    private

    # Reloads the row with a lock: unsaved in-memory changes (or those left by
    # a previous failed update) are discarded; only `attributes` apply.
    def prepare_update
      @block.reload(lock: true)
      ExpectedVersion.check!(@block, @expected_version)
      fail_with(:kind, :immutable) if @attributes.key?(:kind) && @attributes[:kind].to_s != @block.kind
      @block.version += 1
    end

    # Exercises belong to training blocks, recipes to nutrition ones.
    def check_rows_fit_kind
      fail_with(:exercises, :training_only) if !@exercises.nil? && @block.nutrition?
      fail_with(:recipes, :nutrition_only) if !@recipes.nil? && !@block.nutrition?
    end

    # A new sport may not allow the metrics the kept exercises use.
    def revalidate_exercises
      @block.block_exercises.reload.each do |row|
        row.block = @block
        row.validate!
      end
    end

    def fail_with(attribute, error)
      @block.errors.add(attribute, error)
      raise ActiveRecord::RecordInvalid, @block
    end
  end
end
