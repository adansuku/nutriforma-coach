# frozen_string_literal: true

module Ai
  # The deterministic block plan of Ai::FakeClient (NUTRI-056), built from
  # the request context alone (Ai::BlockContext#to_h) and valid for
  # Validators::BlockPlan:
  #   training_session  1 session of up to 5 candidate exercises;
  #   training_week     days_per_week sessions (up to 3 distinct) on spread days;
  #   training_program  a normal and a lighter week (one set less), every
  #                     deload_every_weeks-th program week the lighter one;
  #   nutrition_day     one day of 4 meals (or meals_per_day), recipes picked
  #                     by meal tag when they have one;
  #   nutrition_week    3 distinct days over the 7 days of the week.
  # Without candidates it proposes 2 new items (exercises of a muscle group
  # the injuries allow, or recipes of the candidate foods).
  class FakeBlockPlan
    PER_SESSION = 5
    DISTINCT = 3
    MEALS = %w[breakfast lunch snack dinner].freeze
    NAMES = { "training_session" => "Sesión IA", "training_week" => "Semana IA", "training_program" => "Programa IA",
              "nutrition_day" => "Día IA", "nutrition_week" => "Semana de dieta IA" }.freeze
    EMPTY = %w[new_exercises new_recipes sessions days weeks program].freeze

    def initialize(context)
      @context = context
      @brief = context.fetch(:brief).to_h.stringify_keys
      @kind = @brief["kind"]
    end

    def call
      @plan = EMPTY.index_with { [] }
      @plan["name"] = "#{NAMES.fetch(@kind)} · #{@brief["goal"].presence || @brief["sport"].presence || "equilibrado"}".truncate(120)
      @plan["description"] = "Borrador generado con IA para revisar."
      AiGeneration::TRAINING_BLOCK_KINDS.include?(@kind) ? training : nutrition
      @plan
    end

    private

    def training
      ids = candidate_ids(:exercises) { new_exercises }
      sets = Array(@context[:sets_range]).last || 3
      count = @kind == "training_session" ? 1 : [ days_per_week, DISTINCT ].min
      normal = Array.new(count) { |index| session("s#{index + 1}", "Sesión #{"ABC"[index]}", index, ids, sets) }
      @plan["sessions"] = normal
      return if @kind == "training_session"

      @plan["weeks"] = [ week("w1", "Semana base", normal) ]
      return unless @kind == "training_program"

      light = Array.new(count) { |index| session("l#{index + 1}", "Sesión #{"ABC"[index]} suave", index, ids, [ sets - 1, 1 ].max) }
      @plan["sessions"] += light
      @plan["weeks"] << week("w2", "Semana de descarga", light)
      deload = @context[:deload_every_weeks].to_i.nonzero? || 4
      @plan["program"] = Array.new(@brief["weeks"].to_i) { |index| ((index + 1) % deload).zero? ? "w2" : "w1" }
    end

    def session(ref, name, index, ids, sets)
      picks = Array.new([ PER_SESSION, ids.size ].min) { |offset| ids[(index * 2 + offset) % ids.size] }
      { "ref" => ref, "name" => name, "session_type" => session_type,
        "exercises" => picks.map do |id|
          { "item" => id, "sets" => sets, "reps" => "8-10", "duration_seconds" => nil, "distance_m" => nil,
            "intensity" => nil, "rest_seconds" => 90, "rounds" => nil, "notes" => nil }
        end }
    end

    def week(ref, name, sessions)
      days = spread(days_per_week)
      { "ref" => ref, "name" => name,
        "slots" => days.each_with_index.map { |day, index| { "day_offset" => day, "ref" => sessions[index % sessions.size]["ref"] } } }
    end

    def nutrition
      recipes = @context[:recipes].presence || new_recipes
      return if recipes.empty?

      days = Array.new(@kind == "nutrition_day" ? 1 : DISTINCT) { |index| day("d#{index + 1}", "Día #{index + 1}", index, recipes) }
      @plan["days"] = days
      return if @kind == "nutrition_day"

      @plan["weeks"] = [ { "ref" => "w1", "name" => "Semana tipo",
                           "slots" => Array.new(7) { |offset| { "day_offset" => offset, "ref" => days[offset % days.size]["ref"] } } } ]
    end

    def day(ref, name, index, recipes)
      meals = Array.new(@brief["meals_per_day"].presence&.to_i || MEALS.size) { |position| MEALS[position % MEALS.size] }
      { "ref" => ref, "name" => name, "meals" => meals.each_with_index.map do |meal_type, position|
        tagged = recipes.select { |recipe| Array(recipe["meal_tags"]).include?(meal_type) }.presence || recipes
        { "item" => tagged[(index + position) % tagged.size]["id"], "servings" => 1.0, "meal_type" => meal_type,
          "time" => ::Meal::DEFAULT_TIMES[meal_type] }
      end }
    end

    def candidate_ids(key)
      ids = Array(@context[key]).map { |row| row["id"] }
      ids.presence || yield
    end

    # 2 new exercises of muscle groups the injuries allow; their refs.
    def new_exercises
      groups = ::Exercise::MUSCLE_GROUPS - Array(@context[:excluded_groups])
      @plan["new_exercises"] = Array.new(2) do |index|
        { "ref" => "new-#{index + 1}", "name" => "Ejercicio IA #{index + 1} · #{@brief["sport"]}", "type" => "strength",
          "muscle_group" => groups[index % groups.size], "equipment" => @brief["equipment"].presence || "gym",
          "sport" => @brief["sport"], "level" => @brief["level"].presence || "intermediate",
          "metrics" => Array(@context[:allowed_metrics]).first(3) }
      end
      @plan["new_exercises"].map { |item| item["ref"] }
    end

    # 2 new recipes of the candidate foods, as recipe rows ({ "id", "meal_tags" }).
    def new_recipes
      foods = Array(@context[:foods])
      return [] if foods.empty?

      @plan["new_recipes"] = %w[breakfast lunch].each_with_index.map do |meal_type, index|
        { "ref" => "new-#{index + 1}", "name" => "Receta IA #{index + 1}", "base_servings" => 1, "meal_type" => meal_type,
          "instructions" => "1. Prepara los ingredientes.\n2. Cocina y sirve.",
          "ingredients" => foods.first(2).map { |food| { "food_id" => food["id"], "quantity_g" => 150 } } }
      end
      @plan["new_recipes"].map { |recipe| { "id" => recipe["ref"], "meal_tags" => [] } }
    end

    def session_type
      types = Array(@context[:session_types])
      types.include?("strength") ? "strength" : types.first
    end

    def days_per_week
      (@brief["days_per_week"].presence || 3).to_i.clamp(1, 7)
    end

    # n day offsets spread over the week: 3 → 0, 2, 4.
    def spread(count)
      Array.new(count) { |index| index * 7 / count }
    end
  end
end
