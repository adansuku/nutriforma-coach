# frozen_string_literal: true

module Ai
  module Prompts
    # Prompt + schema (Prompts::BlockSchema) of a block generation (NUTRI-056):
    # a training session/week/program or a nutrition day/week built from the
    # coach's published library. The model references the candidates by id
    # and only creates new items when nothing fits. Rows are kept short:
    #   exercises: id | name | muscle_group | equipment | level
    #   recipes:   id | name | meal tags | kcal per serving | allergens
    #   foods:     id | name | allergens | kcal/100g (new recipes only)
    # The context (BlockContext) carries the same data for Ai::FakeClient.
    class Blocks
      def initialize(context)
        @context = context
        @brief = context.brief
      end

      def request(model:)
        Request.new(task: :blocks, system: system, prompt: prompt, schema: schema, model: model,
                    context: @context.to_h)
      end

      private

      def system
        "#{BASE_SYSTEM}\nYou plan training and nutrition blocks for a coach from the coach's own library: you " \
          "reference existing items by id and only create a new one when nothing in the list fits."
      end

      def prompt
        [ "Plan #{BlockRules::GOALS.fetch(@brief.kind)}.", Prompts.brief_block(brief_lines), "Rules:",
          *BlockRules.new(@context).lines.map { |line| "- #{line}" }, *candidate_sections ].join("\n")
      end

      def brief_lines
        [ ("Sport: #{@brief.sport}" if @brief.sport.present?),
          "Level: #{@brief.level.presence || "any"}", "Equipment: #{@brief.equipment.presence || "any"}",
          ("Weeks: #{@brief.weeks}" if @brief.weeks), ("Days per week: #{@brief.days_per_week}" if @brief.days_per_week),
          ("Minutes per session: #{@brief.session_minutes}" if @brief.session_minutes),
          ("Injured areas: #{@brief.injury_areas.join(", ")}" if @brief.injury_areas.any?),
          ("Diet: #{@brief.diet.join(", ")}" if @brief.diet.any?),
          ("Excluded allergens: #{@brief.forbidden_allergens.join(", ")}" if @brief.forbidden_allergens.any?),
          ("kcal per day: #{@brief.kcal}" if @brief.kcal), ("Meals per day: #{@brief.meals_per_day}" if @brief.meals_per_day),
          ("Goal: #{@brief.goal}" if @brief.goal.present?), ("Notes: #{@brief.notes}" if @brief.notes.present?) ]
      end

      def candidate_sections
        return [ "Candidate exercises (id | name | muscle_group | equipment | level):", lines(@context.exercises, %w[id name muscle_group equipment level]) ] if @brief.training_block?

        [ "Candidate recipes (id | name | meal tags | kcal per serving | allergens):",
          lines(@context.recipes, %w[id name meal_tags kcal allergens]),
          "Foods for new recipes (id | name | allergens | kcal/100g):",
          lines(@context.foods, %w[id name allergens kcal_100g]) ]
      end

      def lines(rows, keys)
        return "(none)" if rows.empty?

        rows.map { |row| keys.map { |key| cell(row[key]) }.join(" | ") }.join("\n")
      end

      def cell(value)
        return value.presence&.join(", ") || "-" if value.is_a?(Array)
        return value.round.to_s if value.is_a?(Numeric)

        value.presence || "-"
      end

      def schema
        BlockSchema.call(sport: @brief.sport, level: @brief.level, equipment: @brief.equipment,
                         metrics: @context.allowed_metrics)
      end
    end
  end
end
