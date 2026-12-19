# frozen_string_literal: true

module Calendar
  # Snapshot of a leaf block as plan drafts (NUTRI-048). Editing the block
  # later never changes what was copied.
  #   session(date) → SessionDraft: type ← session_type (nil when the block
  #     has none), name, sport (the session's, else the root block's), notes
  #     ← description (none from a global template: its description is
  #     written for the coach, and the athlete reads the notes as the
  #     coach's, NUTRI-114), source_block_id ← the session block; each exercise
  #     with every prescription column, its metrics, and `rpe` from
  #     metrics.rpe when it is a number.
  #   meals(date) → one MealDraft per recipe row: recipe, servings, time,
  #     notes and type ← the row's meal_type; for a `meal` block the
  #     request's `meal_type` wins, and a row left without a type raises
  #     Calendar::Error meal_type_required.
  class BlockCopy
    EXERCISE_COLUMNS = %i[exercise_id position sets reps rest_seconds duration_seconds distance_m rounds intensity
                          notes].freeze

    def initialize(block, root:, meal_type: nil)
      @block = block
      @root = root
      @meal_type = meal_type
    end

    def session(date)
      SessionDraft.new(
        date: date,
        attributes: { type: @block.session_type, name: @block.name, sport: @block.sport || @root.sport,
                      notes: (@block.description unless @block.global?), source_block_id: @block.id,
                      allow_substitutions: @block.allow_substitutions },
        exercises: @block.block_exercises.map { |row| exercise(row) }
      )
    end

    def meals(date)
      @block.block_recipes.map do |row|
        type = (@block.kind == "meal" && @meal_type) || row.meal_type
        raise Error, :meal_type_required if type.nil?

        MealDraft.new(date: date, attributes: { recipe_id: row.recipe_id, servings: row.servings, type: type,
                                                time: row.time, notes: row.notes, source_block_id: @block.id,
                                                allow_substitutions: @block.allow_substitutions })
      end
    end

    private

    def exercise(row)
      rpe = row.metrics["rpe"]
      EXERCISE_COLUMNS.index_with { |column| row.public_send(column) }
                      .merge(metrics: row.metrics, rpe: rpe.is_a?(Numeric) ? rpe.round : nil)
    end
  end
end
