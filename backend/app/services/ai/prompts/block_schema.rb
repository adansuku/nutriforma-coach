# frozen_string_literal: true

module Ai
  module Prompts
    # JSON schema of an AI block plan (NUTRI-056): one shape for every block
    # kind, the lists that don't apply to the kind left empty:
    #   name, description,
    #   new_exercises[{ ref, name, type, muscle_group, equipment, sport, level, metrics }],
    #   new_recipes[{ ref, name, base_servings, instructions, ingredients[{ food_id, quantity_g }], meal_type }],
    #   sessions[{ ref, name, session_type, exercises[{ item, sets, reps, duration_seconds, distance_m,
    #              intensity, rest_seconds, rounds, notes }] }],
    #   days[{ ref, name, meals[{ item, servings, meal_type, time }] }],
    #   weeks[{ ref, name, slots[{ day_offset, ref }] }],
    #   program[week ref]
    # Every key is required; optional values are nullable. Ranges and refs are
    # checked by Validators::BlockPlan (no min/max keywords: unsupported).
    module BlockSchema
      STRING = { type: "string" }.freeze
      INTEGER = { type: "integer" }.freeze
      # Nullable values as anyOf (listed as supported by structured outputs;
      # type arrays are not).
      NULLABLE_STRING = { anyOf: [ { type: "string" }, { type: "null" } ] }.freeze
      NULLABLE_INTEGER = { anyOf: [ { type: "integer" }, { type: "null" } ] }.freeze

      module_function

      def call(sport:, level:, equipment:, metrics:)
        Prompts.object(
          name: STRING, description: STRING,
          new_exercises: list(new_exercise(sport, level, equipment, metrics)),
          new_recipes: list(new_recipe),
          sessions: list(Prompts.object(ref: STRING, name: STRING, session_type: NULLABLE_STRING,
                                        exercises: list(exercise_row))),
          days: list(Prompts.object(ref: STRING, name: STRING, meals: list(meal_row))),
          weeks: list(Prompts.object(ref: STRING, name: STRING,
                                     slots: list(Prompts.object(day_offset: INTEGER, ref: STRING)))),
          program: list(STRING)
        )
      end

      def list(items)
        { type: "array", items: items }
      end

      def new_exercise(sport, level, equipment, metrics)
        Prompts.object(
          ref: STRING, name: STRING,
          type: { type: "string", enum: ::Exercise::TYPES },
          muscle_group: { type: "string", enum: ::Exercise::MUSCLE_GROUPS },
          equipment: { type: "string", enum: Array(equipment.presence || ::Profile::EQUIPMENTS) },
          sport: { type: "string", enum: [ sport.to_s ] },
          level: { type: "string", enum: Array(level.presence || ::Exercise::LEVELS) },
          metrics: list({ type: "string", enum: metrics })
        )
      end

      def new_recipe
        ingredient = Prompts.object(food_id: STRING, quantity_g: { type: "number" })
        Prompts.object(ref: STRING, name: STRING, base_servings: INTEGER, instructions: STRING,
                       ingredients: list(ingredient), meal_type: { type: "string", enum: ::Meal::TYPES })
      end

      def exercise_row
        Prompts.object(item: STRING, sets: NULLABLE_INTEGER, reps: NULLABLE_STRING, duration_seconds: NULLABLE_INTEGER,
                       distance_m: NULLABLE_INTEGER, intensity: NULLABLE_STRING, rest_seconds: NULLABLE_INTEGER,
                       rounds: NULLABLE_INTEGER, notes: NULLABLE_STRING)
      end

      def meal_row
        Prompts.object(item: STRING, servings: { type: "number" }, meal_type: { type: "string", enum: ::Meal::TYPES },
                       time: NULLABLE_STRING)
      end
    end
  end
end
