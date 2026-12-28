# frozen_string_literal: true

module Blocks
  # Nutrition summaries of blocks (NUTRI-047), batched: whatever the number
  # of blocks, three queries (the weeks' day slots, the recipe rows of the
  # meals and days, their recipes with allergens). Totals are computed on
  # read (Nutrition::BlockTotals), never cached: a private recipe's macros
  # may change after the block is saved.
  #
  #   summaries → { block_id => { totals:, daily_average:, days_count:,
  #                complete:, diet_tags:, allergens: } } for the nutrition
  #                blocks (training blocks are absent). daily_average and
  #                days_count are only set for a week.
  #   rows(id)  → the BlockRecipe rows of a meal/day, ordered, each with its
  #                recipe (allergens included) already loaded
  #   totals(id) → its Nutrition::BlockTotals
  #   NutritionQuery.diet(recipes) → { diet_tags:, allergens: } of recipes
  #                carrying `allergens` (shared with Blocks::DraftNutrition)
  class NutritionQuery
    def self.call(blocks)
      new(blocks).summaries
    end

    def self.diet(recipes)
      { diet_tags: Nutrition::BlockDiet.diet_tags(recipes, prefs: Profile::DIET_PREFS),
        allergens: Nutrition::BlockDiet.allergens(recipes) }
    end

    def initialize(blocks)
      blocks = Array(blocks).select(&:nutrition?).uniq(&:id)
      @weeks, @leaves = blocks.partition(&:composite?)
    end

    def summaries
      @summaries ||= @leaves.to_h { |block| [ block.id, leaf_summary(block.id) ] }
                            .merge(@weeks.to_h { |week| [ week.id, week_summary(week.id) ] })
    end

    def rows(block_id)
      rows_by_block.fetch(block_id, [])
    end

    def totals(block_id)
      @totals ||= {}
      @totals[block_id] ||= Nutrition::BlockTotals.new(rows(block_id).map { |row| totals_input(row) })
    end

    private

    def leaf_summary(block_id)
      recipes = rows(block_id).map(&:recipe)
      { totals: totals(block_id).totals, daily_average: nil, days_count: nil, complete: totals(block_id).complete?,
        **self.class.diet(recipes) }
    end

    def week_summary(week_id)
      day_ids = day_ids_by_week.fetch(week_id, [])
      Nutrition::BlockTotals.week(day_ids.map { |id| totals(id) })
                            .merge(self.class.diet(day_ids.flat_map { |id| rows(id).map(&:recipe) }))
    end

    # One entry per slot: a day used on two days of the week counts twice.
    def day_ids_by_week
      @day_ids_by_week ||= if @weeks.empty?
        {}
      else
        BlockSlot.where(parent_block_id: @weeks.map(&:id)).order(:day_offset, :position, :id)
                 .pluck(:parent_block_id, :child_block_id)
                 .group_by(&:first).transform_values { |pairs| pairs.map(&:last) }
      end
    end

    def rows_by_block
      @rows_by_block ||= begin
        ids = @leaves.map(&:id) | day_ids_by_week.values.flatten
        rows = ids.empty? ? [] : BlockRecipe.where(block_id: ids).order(:position, :id).to_a
        ActiveRecord::Associations::Preloader.new(records: rows, associations: :recipe,
                                                  scope: Recipe.with_allergens).call
        rows.group_by(&:block_id)
      end
    end

    def totals_input(row)
      Nutrition::BlockTotals.row(id: row.id, servings: row.servings, meal_type: row.meal_type, time: row.time,
                                 recipe: row.recipe)
    end
  end
end
