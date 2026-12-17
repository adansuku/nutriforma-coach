# frozen_string_literal: true

module Calendar
  # Turns a block and the apply options into dated drafts (NUTRI-048):
  # the tree (Blocks::TreeQuery) is expanded into leaves (Blocks::Schedule),
  # laid on dates (Calendar::Tiling) and each leaf becomes drafts:
  #   - a training session → one SessionDraft (Calendar::BlockCopy);
  #   - a meal or nutrition day → one MealDraft per recipe row.
  # Leaf blocks, their rows and the recipes (with allergens) load in batch.
  #
  #   sessions / meals → drafts in date order (then the leaves' order)
  #   recipes          → the recipes of the meals, with `allergens`
  #   sports           → sports of the block and its sessions (warnings)
  #   starts_on / ends_on → the range asked (the operation's dates)
  # Raises Calendar::Error: too_deep, until_before_start, span_too_long,
  # meal_type_required.
  class BlockExpansion
    attr_reader :options

    def initialize(block:, options:)
      @block = block
      @options = options
    end

    def sessions
      build
      @sessions
    end

    def meals
      build
      @meals
    end

    def empty?
      sessions.empty? && meals.empty?
    end

    def dates
      (sessions + meals).map(&:date)
    end

    def starts_on
      tiling.starts_on
    end

    def ends_on
      tiling.ends_on
    end

    def recipes
      @recipes ||= Recipe.with_allergens.where(id: meals.map { |draft| draft.attributes[:recipe_id] }.uniq).to_a
    end

    def sports
      leaf_blocks.values.select(&:session?).map(&:sport).push(@block.sport).compact.uniq
    end

    private

    def build
      return if @sessions

      @sessions = []
      @meals = []
      tiling.dated_entries.each do |leaf|
        copy = BlockCopy.new(leaf_blocks.fetch(leaf[:block_id]), root: @block, meal_type: options.meal_type)
        leaf[:kind] == Blocks::Schedule::SESSION_KIND ? @sessions << copy.session(leaf[:date]) : @meals.concat(copy.meals(leaf[:date]))
      end
    end

    def schedule
      @schedule ||= Blocks::Schedule.new(Blocks::TreeQuery.call(@block)).tap(&:leaves)
    rescue Blocks::Schedule::TooDeep
      raise Error, :too_deep
    end

    def tiling
      @tiling ||= Tiling.new(entries: schedule.leaves, length_days: schedule.length_days, starts_on: options.starts_on,
                             until_on: options.until_on, weekdays: options.weekdays)
    rescue Tiling::InvalidRange => e
      raise Error.new(e.reason, max_days: Tiling::MAX_SPAN_DAYS)
    end

    def leaf_blocks
      @leaf_blocks ||= Block.where(id: schedule.leaves.map { |leaf| leaf[:block_id] }.uniq)
                            .includes(:block_exercises, :block_recipes).index_by(&:id)
    end
  end
end
