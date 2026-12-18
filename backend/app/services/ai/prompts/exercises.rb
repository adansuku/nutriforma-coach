# frozen_string_literal: true

module Ai
  module Prompts
    # Prompt + schema to generate `brief.count` exercises of the brief's sport
    # (NUTRI-055). Only existing Exercise columns are asked for.
    class Exercises
      def initialize(brief, allowed_metrics:)
        @brief = brief
        @metrics = allowed_metrics
      end

      def request(model:)
        Request.new(task: :exercises, system: system, prompt: prompt, schema: schema, model: model,
                    context: { brief: @brief.to_h, allowed_metrics: @metrics })
      end

      private

      def system
        "#{BASE_SYSTEM}\nYou design training exercises: safe, well-known movements with a precise name."
      end

      def prompt
        <<~TEXT
          Create exactly #{@brief.count} different exercises for the sport "#{@brief.sport}".
          #{Prompts.brief_block(brief_lines)}
          Rules:
          - "sport" is always "#{@brief.sport}".
          - "metrics" says how the exercise is prescribed; use only: #{@metrics.join(", ")}.
          - "name" is unique, at most 120 characters, in Spanish.
        TEXT
      end

      def brief_lines
        [ "Level: #{@brief.level.presence || "any"}",
          "Equipment: #{@brief.equipment.presence || "any"}",
          ("Goal: #{@brief.goal}" if @brief.goal.present?),
          ("Notes: #{@brief.notes}" if @brief.notes.present?) ]
      end

      def schema
        Prompts.items_schema(
          name: { type: "string" },
          type: { type: "string", enum: ::Exercise::TYPES },
          muscle_group: { type: "string", enum: ::Exercise::MUSCLE_GROUPS },
          equipment: { type: "string", enum: Array(@brief.equipment.presence || ::Profile::EQUIPMENTS) },
          sport: { type: "string", enum: [ @brief.sport ] },
          level: { type: "string", enum: Array(@brief.level.presence || ::Exercise::LEVELS) },
          metrics: { type: "array", items: { type: "string", enum: @metrics } }
        )
      end
    end
  end
end
