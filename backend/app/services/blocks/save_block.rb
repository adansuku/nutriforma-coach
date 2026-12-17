# frozen_string_literal: true

module Blocks
  # Creates or updates an organization's block (NUTRI-046). Authorization
  # happens before (LibraryItemPolicy). Everything runs in one transaction;
  # on any error nothing is saved.
  #
  #   - attributes: name, description, sport, session_type, tags, status;
  #     `kind` only on create (only the training kinds for now). Sending a
  #     different `kind` on update is a `kind` error.
  #   - exercises / slots: nil keeps the block's rows; an Array (even
  #     empty) replaces them, in array order (ReplaceExercises/ReplaceSlots).
  #   - create: the block belongs to the organization, `created_by` is the
  #     user, starts as `draft` and `source` is "manual" unless given.
  #   - update: reloads and locks the row, checks `expected_version` (optimistic lock)
  #     and increments `version` on every successful update.
  #
  # Errors, for the controller to map:
  #   ActiveRecord::RecordInvalid → 422 (the record is the block or the
  #     exercise/slot row; every message is i18n'd). Referenced exercises or
  #     child blocks out of reach are 422 too, never 404.
  #   Blocks::StaleVersion → 409.
  class SaveBlock
    ATTRIBUTES = %i[name description sport session_type tags status].freeze

    def self.create(organization:, user:, attributes:, exercises: nil, slots: nil, source: "manual",
                    source_session_id: nil)
      attributes = attributes.to_h.symbolize_keys
      block = Block.new(organization: organization, created_by: user, kind: attributes[:kind], status: "draft",
                        source: source, source_session_id: source_session_id)
      new(block, attributes: attributes, exercises: exercises, slots: slots).call
    end

    def self.update(block, attributes:, exercises: nil, slots: nil, expected_version: nil)
      new(block, attributes: attributes, exercises: exercises, slots: slots, expected_version: expected_version).call
    end

    def initialize(block, attributes:, exercises:, slots:, expected_version: nil)
      @block = block
      @attributes = attributes.to_h.symbolize_keys
      @exercises = exercises
      @slots = slots
      @expected_version = expected_version
    end

    def call
      ActiveRecord::Base.transaction do
        @block.persisted? ? prepare_update : check_kind_supported
        @block.assign_attributes(@attributes.slice(*ATTRIBUTES))
        @block.save!
        ReplaceExercises.new(@block, @exercises).call unless @exercises.nil?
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
      check_version
      fail_with(:kind, :immutable) if @attributes.key?(:kind) && @attributes[:kind].to_s != @block.kind
      @block.version += 1
    end

    def check_version
      return if @expected_version.nil? || @expected_version.to_s.empty?

      expected = Integer(@expected_version.to_s, 10, exception: false)
      fail_with(:version, :invalid) if expected.nil?
      raise StaleVersion, @block.version if expected != @block.version
    end

    # The column takes the nutrition kinds too (NUTRI-047); the API doesn't yet.
    def check_kind_supported
      kind = @block.kind
      fail_with(:kind, :not_supported) if Block::KINDS.include?(kind) && Block::TRAINING_KINDS.exclude?(kind)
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
