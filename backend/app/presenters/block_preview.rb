# frozen_string_literal: true

# Everything the read-only preview of a block shows (NUTRI-114), loaded in
# batch: the number of queries doesn't grow with its days or exercises.
#   sessions_on(day) → the sessions of a day (offset), their exercises loaded
#   weeks            → a program's children: [Week], `days` being
#                      { weekday offset from the week's start => sessions }
#   prescription(session, row) → the sport items of an exercise row
#                      [{ key, label, value }] (PrescriptionSerializer)
#   nutrition        → Blocks::DraftNutrition of a diet block
#   meals(day)       → a nutrition day's meals [{ meal_type:, time:, totals:,
#                      rows: }] (the block itself, or a day of a week)
#   row_totals(day, row) → the rounded totals of one of those rows
class BlockPreview
  Week = Data.define(:block, :day_offset, :length_days, :days)

  # A BlockExercise keeps its RPE in `metrics`; a session's exercise, which
  # PrescriptionSerializer expects, has a column of its own.
  class Row < SimpleDelegator
    def rpe
      nil
    end
  end

  attr_reader :block

  def initialize(block)
    @block = block
  end

  def sessions_on(day)
    sessions_by_day.fetch(day, [])
  end

  def weeks
    @weeks ||= tree.slots.map do |slot|
      length = Blocks::Schedule.new(slot.child).length_days
      span = slot.day_offset...(slot.day_offset + length)
      Week.new(block: children.fetch(slot.child.id), day_offset: slot.day_offset, length_days: length,
               days: sessions_by_day.slice(*span).transform_keys { |day| day - slot.day_offset })
    end
  end

  def prescription(session, row)
    @serializers ||= Hash.new do |cache, sport|
      cache[sport] = PrescriptionSerializer.new(Backoffice::Panel::BlocksHelper.sport_metrics(sport))
    end
    @serializers[session.sport].call(Row.new(row))
  end

  def nutrition
    @nutrition ||= Blocks::DraftNutrition.for_block(@block)
  end

  def meals(day)
    rows = nutrition_rows.rows(day.id).index_by(&:id)
    nutrition_rows.totals(day.id).meals.map do |meal|
      meal.slice(:meal_type, :time, :totals).merge(rows: rows.values_at(*meal[:recipe_row_ids]))
    end
  end

  def row_totals(day, row)
    @row_totals ||= {}
    (@row_totals[day.id] ||= nutrition_rows.totals(day.id).row_totals)[row.id]
  end

  private

  def nutrition_rows
    @nutrition_rows ||= Blocks::NutritionQuery.new([ @block ])
  end

  def tree
    @tree ||= Blocks::TreeQuery.call(@block)
  end

  def sessions_by_day
    @sessions_by_day ||= Blocks::Schedule.new(tree).entries.group_by { |entry| entry[:day_offset] }
                                         .transform_values { |entries| entries.map { |entry| sessions.fetch(entry[:session_block_id]) } }
  end

  # A program lists its sessions by name only.
  def sessions
    @sessions ||= begin
      ids = Blocks::Schedule.new(tree).entries.map { |entry| entry[:session_block_id] }.uniq
      scope = Block.where(id: ids)
      scope = scope.includes(block_exercises: :exercise) unless @block.kind == "training_program"
      scope.index_by(&:id)
    end
  end

  def children
    @children ||= Block.where(id: tree.slots.map { |slot| slot.child.id }.uniq).index_by(&:id)
  end
end
