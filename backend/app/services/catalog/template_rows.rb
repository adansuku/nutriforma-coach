# frozen_string_literal: true

module Catalog
  # The rows of a template (NUTRI-114) as unsaved BlockExercise, BlockRecipe
  # and BlockSlot records in their final order, with the names and keys of
  # the file resolved to the global catalog's ids. Raises
  # Catalog::InvalidContent on an unknown name, key or field, or when the
  # template has no row at all.
  # `blocks`: { catalog_key => saved template }, filled children first.
  class TemplateRows
    EXERCISE_COLUMNS = Blocks::ReplaceExercises::COLUMNS.map(&:to_s).freeze
    RECIPE_COLUMNS = Blocks::ReplaceRecipes::COLUMNS.map(&:to_s).freeze
    SLOT_FIELDS = %w[day block].freeze

    def initialize(blocks)
      @blocks = blocks
    end

    def call(entry)
      rows = exercises(entry) + recipes(entry) + slots(entry)
      entry.fail!("has no exercises, recipes or slots") if rows.empty?

      rows
    end

    private

    def exercises(entry)
      entry.rows("exercises", [ "exercise", *EXERCISE_COLUMNS ]).each_with_index.map do |row, position|
        id = exercise_ids[row["exercise"]] || entry.fail!("unknown exercise #{row["exercise"].inspect}")
        BlockExercise.new(exercise_id: id, position: position, **row.slice(*EXERCISE_COLUMNS))
      end
    end

    def recipes(entry)
      entry.rows("recipes", [ "recipe", *RECIPE_COLUMNS ]).each_with_index.map do |row, position|
        id = recipe_ids[row["recipe"]] || entry.fail!("unknown recipe #{row["recipe"].inspect}")
        BlockRecipe.new(recipe_id: id, position: position, **row.slice(*RECIPE_COLUMNS))
      end
    end

    # By day; `position` counts within each day, in the file's order.
    def slots(entry)
      rows = entry.rows("slots", SLOT_FIELDS)
      entry.fail!("every slot needs an integer `day`") unless rows.all? { |row| row["day"].is_a?(Integer) }

      rows.group_by { |row| row["day"] }.sort.flat_map do |day, same_day|
        same_day.each_with_index.map do |row, position|
          BlockSlot.new(child_block: @blocks.fetch(row["block"]), day_offset: day, position: position)
        end
      end
    end

    def exercise_ids
      @exercise_ids ||= ids_by_name(Exercise)
    end

    def recipe_ids
      @recipe_ids ||= ids_by_name(Recipe)
    end

    # Names aren't unique in the database: a published item wins, then the
    # oldest one. A retired item still resolves, so staff never break a load.
    def ids_by_name(model)
      model.global.order(:status, created_at: :desc).pluck(:name, :id).to_h
    end
  end
end
