# frozen_string_literal: true

module Blocks
  # Nutrition of a meal, day or week being edited, before it is saved
  # (NUTRI-052): the numbers Blocks::NutritionQuery gives the same block
  # once saved, through the same row mapping (Nutrition::BlockTotals.row),
  # so the editor's live totals always match the API. Read-only and batched:
  # one query for a meal/day, three for a week, whatever the number of rows.
  #
  #   new(organization:, kind:, recipes: [], slots: [], target: nil)
  #     recipes - meal/day rows [{ recipe_id, servings, meal_type, time,
  #               notes, key }] (Blocks::DraftInput); rows whose recipe is
  #               outside Recipe.library_for(organization) are ignored.
  #     slots   - week slots [{ child_block_id, day_offset }]; a child that
  #               isn't a nutrition_day of the organization is ignored and
  #               the last slot of a day wins (one day per weekday).
  #     target  - a block target (Nutrition::BlockTarget); an invalid one
  #               counts as none.
  #     A nil organization is the global catalog: a global template's rows
  #     and children (NUTRI-114).
  #   for_block(block) → the draft of a saved block (its rows, slots, target)
  #
  #   summary       → what NutritionQuery#summaries holds for the saved block
  #   totals, complete?, daily_average (week), diet_tags, allergens
  #   rows          → meal/day accepted rows, each with its `recipe`
  #   row_totals    → { key => rounded totals } (meal/day)
  #   meals         → Nutrition::BlockTotals#meals (recipe_row_ids are keys)
  #   days          → week: [{ day_offset:, block:, totals:, complete: }]
  #   deviation     → Nutrition::TargetDeviation of the totals (meal/day) or
  #                   the daily average (week); {} without a target
  class DraftNutrition
    attr_reader :target

    def self.for_block(block)
      recipes = block.recipe_leaf? ? block.block_recipes.map { |row| saved_row(row) } : []
      slots = block.composite? ? block.slots.map { |slot| slot.slice(:child_block_id, :day_offset) } : []
      new(organization: block.organization, kind: block.kind, recipes: recipes, slots: slots, target: block.target)
    end

    def self.saved_row(row)
      row.slice(:recipe_id, :servings, :meal_type, :time, :notes).merge("key" => row.id)
    end
    private_class_method :saved_row

    def initialize(organization:, kind:, recipes: [], slots: [], target: nil)
      raise ArgumentError, "#{kind} is not a nutrition kind" unless Block::NUTRITION_KINDS.include?(kind.to_s)

      @organization = organization
      @week = kind.to_s == "nutrition_week"
      @recipe_input = @week ? [] : Array(recipes)
      @slot_input = @week ? Array(slots) : []
      target = Nutrition::BlockTarget.normalize(target)
      @target = target if Nutrition::BlockTarget.errors(target).empty?
    end

    def summary
      @summary ||= @week ? week_summary : leaf_summary
    end

    %i[totals daily_average diet_tags allergens].each { |key| define_method(key) { summary[key] } }

    def complete?
      summary[:complete]
    end

    def rows
      @rows ||= begin
        drafts = @recipe_input.each_with_index.filter_map { |row, index| DraftInput.recipe_row(row, index) }
        recipes = library_recipes(drafts.map { |row| row[:recipe_id] }.uniq)
        drafts.filter_map { |row| (recipe = recipes[row[:recipe_id]]) && row.except(:recipe_id).merge(recipe: recipe) }
      end
    end

    def row_totals
      @week ? {} : leaf_totals.row_totals
    end

    def meals
      @week ? [] : leaf_totals.meals
    end

    def days
      day_slots.map do |offset, day|
        totals = day_query.totals(day.id)
        { day_offset: offset, block: day, totals: totals.totals, complete: totals.complete? }
      end
    end

    def deviation
      return {} unless @target

      actual = @week ? daily_average : totals
      Nutrition::TargetDeviation.call(actual: actual || Nutrition::BlockTotals.round(Nutrition::BlockTotals::ZERO),
                                      target: @target)
    end

    private

    def leaf_summary
      { totals: leaf_totals.totals, daily_average: nil, days_count: nil, complete: leaf_totals.complete?,
        **NutritionQuery.diet(rows.map { |row| row[:recipe] }) }
    end

    def week_summary
      ids = day_slots.map { |_offset, day| day.id }
      Nutrition::BlockTotals.week(ids.map { |id| day_query.totals(id) })
                            .merge(NutritionQuery.diet(ids.flat_map { |id| day_query.rows(id).map(&:recipe) }))
    end

    def leaf_totals
      @leaf_totals ||= Nutrition::BlockTotals.new(rows.map do |row|
        Nutrition::BlockTotals.row(id: row[:key], servings: row[:servings], meal_type: row[:meal_type], time: row[:time],
                                   recipe: row[:recipe])
      end)
    end

    def library_recipes(ids)
      return {} if ids.empty?

      library = @organization ? Recipe.library_for(@organization) : Recipe.global
      library.with_allergens.where(id: ids).index_by(&:id)
    end

    # [[day_offset, day block]] by day, the last slot of a day winning.
    def day_slots
      @day_slots ||= begin
        by_day = @slot_input.filter_map { |slot| DraftInput.slot(slot) }.to_h
        days = by_day.empty? ? {} : Block.where(organization_id: @organization&.id, kind: "nutrition_day", id: by_day.values.uniq)
                                         .index_by(&:id)
        by_day.filter_map { |offset, id| [ offset, days[id] ] if days[id] }.sort_by(&:first)
      end
    end

    def day_query
      @day_query ||= NutritionQuery.new(day_slots.map(&:last))
    end
  end
end
