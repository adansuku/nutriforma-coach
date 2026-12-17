# frozen_string_literal: true

module Blocks
  # Replaces a session block's exercises (NUTRI-046) with
  # `[{ exercise_id:, sets:, reps:, duration_seconds:, distance_m:,
  # intensity:, rest_seconds:, rounds:, notes:, metrics: {} }, ...]`.
  # The array order is the order: `position` is renumbered 0..n-1. Every
  # exercise must be in the organization's library (published global or its
  # own); otherwise, or with a malformed list, raises
  # ActiveRecord::RecordInvalid on the block (`exercises` error). Row
  # validations (metrics per sport, session-only) raise on the row. Runs
  # inside Blocks::SaveBlock's transaction.
  class ReplaceExercises
    COLUMNS = %i[sets reps duration_seconds distance_m intensity rest_seconds rounds notes metrics].freeze

    def initialize(block, rows)
      @block = block
      @rows = rows
    end

    def call
      fail_with(:invalid_list) unless well_formed?
      exercises = Exercise.library_for(@block.organization).where(id: exercise_ids).index_by(&:id)
      fail_with(:outside_library) unless (exercise_ids - exercises.keys).empty?

      BlockExercise.where(block_id: @block.id).delete_all
      rows.each_with_index do |row, index|
        BlockExercise.create!(row.slice(*COLUMNS).compact.merge(block: @block, position: index,
                                                                exercise: exercises.fetch(row[:exercise_id])))
      end
      @block.block_exercises.reset
    end

    private

    def well_formed?
      @rows.is_a?(Array) && @rows.all? { |row| row.is_a?(Hash) && row.with_indifferent_access[:exercise_id].present? }
    end

    def rows
      @normalized ||= @rows.map do |row|
        row.with_indifferent_access.tap { |r| r[:exercise_id] = r[:exercise_id].to_s.downcase }
      end
    end

    def exercise_ids
      rows.map { |row| row[:exercise_id] }.uniq
    end

    def fail_with(error)
      @block.errors.add(:exercises, error)
      raise ActiveRecord::RecordInvalid, @block
    end
  end
end
