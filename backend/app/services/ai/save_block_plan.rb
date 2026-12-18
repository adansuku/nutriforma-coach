# frozen_string_literal: true

module Ai
  # Saves a validated AI block plan (Validators::BlockPlan::Result, NUTRI-056)
  # in one transaction, bottom-up:
  #   1. the new library items the rows use, as drafts (Ai::SaveDraft);
  #   2. sessions (exercise rows) / nutrition days (recipe rows, servings
  #      scaled to the brief's kcal by Ai::ScaleDay, `target: { kcal }`);
  #   3. weeks (slots on day_offset 0–6), then the program (a slot per entry
  #      of `program`, day_offset 7 × index).
  # Every block goes through Blocks::SaveBlock.create: `draft`, source "ai",
  # created_by the generation's user (nil in support mode), the brief's sport
  # on training blocks. The root takes the plan's name and description.
  # Any ActiveRecord::RecordInvalid rolls everything back and raises
  # Ai::InvalidOutputError (→ failed invalid_output); the errors are logged.
  # → Result: root `block`, `item_ids` (new drafts) and `warnings`
  # (kcal_off_target, Ai::ScaleDay).
  class SaveBlockPlan
    Result = Data.define(:block, :item_ids, :warnings)

    def initialize(generation, brief)
      @generation = generation
      @brief = brief
      @warnings = []
    end

    def call(plan)
      @plan = plan
      ActiveRecord::Base.transaction do
        save_draft = SaveDraft.new(@generation)
        @item_ids = plan.new_items.transform_values { |outcome| save_draft.call(outcome).id }
        leaves = plan.sessions.to_h { |ref, session| [ ref, save_session(ref, session) ] }
                     .merge(plan.days.to_h { |ref, day| [ ref, save_day(ref, day) ] })
        weeks = plan.weeks.to_h { |ref, week| [ ref, save_week(ref, week, leaves) ] }
        root = root_level == :program ? save_program(weeks) : { leaf: leaves, week: weeks }.fetch(root_level).fetch(plan.root)
        Result.new(block: root, item_ids: @item_ids.values, warnings: @warnings)
      end
    rescue ActiveRecord::RecordInvalid => e
      Rails.logger.info("[Ai::SaveBlockPlan] #{@generation.id}: #{e.record.class.name} #{e.record.errors.full_messages.to_sentence}")
      raise InvalidOutputError, "the plan could not be saved"
    end

    private

    def save_session(ref, session)
      rows = session[:rows].map { |row| row[:attributes].merge(exercise_id: item_id(row), metrics: {}) }
      create(root?(:leaf, ref), session[:name], { kind: "training_session", session_type: session[:session_type] },
             exercises: rows)
    end

    def save_day(ref, day)
      scaled = ScaleDay.new(day, recipe_ids: day[:rows].map { |row| item_id(row) }, kcal: @brief.kcal).call
      @warnings.concat(scaled.warnings)
      create(root?(:leaf, ref), day[:name], { kind: "nutrition_day", target: target }, recipes: scaled.rows)
    end

    def save_week(ref, week, leaves)
      slots = week[:slots].map { |slot| { child_block_id: leaves.fetch(slot[:ref]).id, day_offset: slot[:day_offset] } }
      kind = @brief.training_block? ? "training_week" : "nutrition_week"
      create(root?(:week, ref), week[:name], { kind: kind, target: (target unless @brief.training_block?) }, slots: slots)
    end

    def save_program(weeks)
      slots = @plan.program.each_with_index.map do |ref, index|
        { child_block_id: weeks.fetch(ref).id, day_offset: index * BlockSlot::DAYS_IN_WEEK }
      end
      create(true, @plan.name, { kind: "training_program" }, slots: slots)
    end

    # :leaf (session/day kinds), :week (week kinds) or :program.
    def root_level
      return :program if @brief.program?

      @brief.weekly? || @brief.kind == "nutrition_week" ? :week : :leaf
    end

    def root?(level, ref)
      root_level == level && ref == @plan.root
    end

    # The root takes the plan's name and description.
    def create(root, name, attributes, **rows)
      attributes = attributes.merge(name: root ? @plan.name : name, description: (@plan.description if root))
      attributes[:sport] = @brief.sport if @brief.training_block?
      Blocks::SaveBlock.create(organization: @generation.organization, user: @generation.user,
                               attributes: attributes.compact, source: "ai", **rows)
    end

    def item_id(row)
      row[:new] ? @item_ids.fetch(row[:item]) : row[:item]
    end

    def target
      { "kcal" => @brief.kcal } if @brief.kcal
    end
  end
end
