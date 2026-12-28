# frozen_string_literal: true

# A block of an organization, or a global template (`origin`, NUTRI-114)
# (NUTRI-046/047). `summary` for lists and nested children, with `nutrition` (Blocks::NutritionQuery summary; null for the
# training kinds) and `target` (NUTRI-052; null without one); `detail` adds the length in days and the session's
# exercises, the meal/day's recipes and meals, or the composite's slots;
# `schedule` is the expanded calendar of Blocks::Schedule. Counts, nutrition
# and recipe rows come precomputed, so nothing here queries.
# See docs/03-api/contrato-api.md §12.
class BlockSerializer
  SUMMARY_FIELDS = %i[id kind name description sport session_type tags status target source organization_id
                      created_by_id copied_from_id source_session_id version allow_substitutions].freeze
  EXERCISE_ROW_FIELDS = %i[id position sets reps duration_seconds distance_m intensity rest_seconds rounds notes
                           metrics].freeze
  EXERCISE_FIELDS = %i[id name type muscle_group sport image_url].freeze
  RECIPE_ROW_FIELDS = %i[id position servings meal_type time notes].freeze
  RECIPE_FIELDS = %i[id name kcal protein carbs fat fiber_g tags image_url status organization_id].freeze

  def self.summary(block, items_count:, nutrition: nil)
    SUMMARY_FIELDS.index_with { |field| block.public_send(field) }
                  .merge(origin: block.global? ? "global" : "organization", items_count: items_count, nutrition: nutrition,
                         created_at: block.created_at.iso8601, updated_at: block.updated_at.iso8601)
  end

  # nutrition: { block_id => summary }; recipes: the block's rows and their
  # Nutrition::BlockTotals (Blocks::NutritionQuery#rows / #totals), for a
  # meal or nutrition day.
  def self.detail(block, counts:, length_days:, nutrition: {}, recipes: nil)
    body = summary(block, items_count: counts[block.id], nutrition: nutrition[block.id]).merge(length_days: length_days)
    return body.merge(exercises: block.block_exercises.map { |row| exercise_row(row) }) if block.session?
    return body.merge(recipe_rows(*recipes)) if block.recipe_leaf?

    body.merge(slots: block.slots.map do |slot|
      { id: slot.id, day_offset: slot.day_offset, position: slot.position,
        child: summary(slot.child_block, items_count: counts[slot.child_block_id],
                                         nutrition: nutrition[slot.child_block_id]) }
    end)
  end

  # entries: Blocks::Schedule#entries; blocks: { id => Block } of its sessions.
  def self.schedule(block, length_days:, entries:, blocks:, counts:)
    days = entries.group_by { |entry| entry[:day_offset] }.map do |day_offset, day_entries|
      { day_offset: day_offset, sessions: day_entries.map do |entry|
        session = blocks.fetch(entry[:session_block_id])
        { position: entry[:position], block: summary(session, items_count: counts[session.id]) }
      end }
    end
    { block_id: block.id, length_days: length_days, days: days }
  end

  def self.exercise_row(row)
    EXERCISE_ROW_FIELDS.index_with { |field| row.public_send(field) }
                       .merge(exercise: EXERCISE_FIELDS.index_with { |field| row.exercise.public_send(field) })
  end
  private_class_method :exercise_row

  def self.recipe_rows(rows, totals)
    row_totals = totals.row_totals
    { recipes: rows.map do |row|
      RECIPE_ROW_FIELDS.index_with { |field| row.public_send(field) }
                       .merge(recipe: RECIPE_FIELDS.index_with { |field| row.recipe.public_send(field) }
                                                   .merge(allergens: Array(row.recipe[:allergens]).compact.uniq.sort),
                              totals: row_totals[row.id])
    end, meals: totals.meals }
  end
  private_class_method :recipe_rows
end
