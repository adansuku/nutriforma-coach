# frozen_string_literal: true

module Demo
  # The organization's own library (exercises and recipes, published) and its
  # reusable blocks: training sessions, weeks and 8-week programs per sport,
  # plus a nutrition week. Everything goes through Library::SaveItem and
  # Blocks::SaveBlock, like the panel does. Returns the nutrition week, which
  # the clients' calendars use (their training comes from the Nutriforma
  # templates, see Accounts::CLIENTS).
  class BuildLibrary
    PROGRAM_WEEKS = 8

    def initialize(organization:, author:)
      @organization = organization
      @author = author
    end

    def call
      @exercises = build_exercises
      @recipes = build_recipes
      build_weeks(build_sessions).each { |sport, week| program(sport, week) }
      build_nutrition
    end

    private

    def t(key, **)
      I18n.t("demo.#{key}", locale: Accounts::LOCALE, **)
    end

    def save_item(model, attributes, ingredients: nil)
      Library::SaveItem.create(model, organization: @organization, user: @author,
                                      attributes: attributes.merge(status: "published"), ingredients: ingredients)
    end

    def block(kind, name, sport: nil, session_type: nil, exercises: nil, recipes: nil, slots: nil, tags: [])
      Blocks::SaveBlock.create(
        organization: @organization, user: @author, exercises: exercises, recipes: recipes, slots: slots,
        attributes: { kind: kind, name: name, sport: sport, session_type: session_type, status: "published",
                      tags: tags, description: t("blocks.descriptions.week") }
      )
    end

    # --- Library --------------------------------------------------------

    EXERCISES = {
      hill_repeats: { type: "cardio", muscle_group: "legs", equipment: "home", sport: "trail", level: "intermediate",
                      metrics: %w[duration_minutes heart_rate_zone] },
      bulgarian_split: { type: "strength", muscle_group: "legs", equipment: "gym", sport: "gym",
                         level: "advanced", metrics: %w[sets reps rir] },
      combo_bag: { type: "technique", muscle_group: "full_body", equipment: "gym", sport: "boxing",
                   level: "intermediate", metrics: %w[rounds work_seconds rest_seconds] },
      shadow_rounds: { type: "technique", muscle_group: "full_body", equipment: "home", sport: "boxing",
                       level: "beginner", metrics: %w[rounds work_seconds rest_seconds] },
      bandeja_wall: { type: "technique", muscle_group: "shoulders", equipment: "home", sport: "padel",
                      level: "intermediate", metrics: %w[sets reps duration_minutes] },
      sled_push: { type: "strength", muscle_group: "legs", equipment: "gym", sport: "hyrox", level: "advanced",
                   metrics: %w[distance_m weight_kg rounds] }
    }.freeze

    def build_exercises
      EXERCISES.to_h do |key, attributes|
        name = t("library.exercises.#{key}.name")
        instructions = t("library.exercises.#{key}.instructions")
        [ key, save_item(Exercise, attributes.merge(name: name, instructions: instructions)) ]
      end
    end

    RECIPES = {
      carb_bowl: { tag: "lunch", ingredients: [ [ "Arroz blanco (cocido)", 220 ], [ "Pechuga de pollo", 150 ],
                                                [ "Brócoli", 100 ], [ "Aceite de oliva virgen extra", 10 ] ] },
      recovery_oats: { tag: "breakfast", ingredients: [ [ "Avena (copos)", 70 ], [ "Leche semidesnatada", 250 ],
                                                        [ "Plátano", 100 ], [ "Semillas de chía", 10 ] ] },
      fish_dinner: { tag: "dinner", ingredients: [ [ "Merluza", 180 ], [ "Patata (cocida)", 200 ], [ "Espinacas", 100 ],
                                                   [ "Aceite de oliva virgen extra", 8 ] ] },
      lentil_stew: { tag: "lunch", ingredients: [ [ "Lentejas (cocidas)", 250 ], [ "Zanahoria", 80 ], [ "Cebolla", 50 ],
                                                   [ "Aceite de oliva virgen extra", 8 ] ] }
    }.freeze

    def build_recipes
      foods = Food.global.index_by(&:name)
      RECIPES.to_h do |key, data|
        ingredients = data[:ingredients].map { |name, grams| { food_id: foods.fetch(name).id, quantity_g: grams } }
        attributes = { name: t("library.recipes.#{key}.name"), instructions: t("library.recipes.#{key}.instructions"),
                       base_servings: 1, tags: [ data[:tag] ] }
        [ key, save_item(Recipe, attributes, ingredients: ingredients) ]
      end
    end

    # --- Training blocks ------------------------------------------------

    def catalog_exercises(sport, count)
      Exercise.global.published.where(sport: sport).order(:name).limit(count).to_a
    end

    def named_exercises(*names)
      Exercise.global.published.where(name: names).in_order_of(:name, names).to_a
    end

    def rows(*exercises, **fields)
      exercises.flatten.map { |exercise| { exercise_id: exercise.id, **fields } }
    end

    def build_sessions
      {
        trail_hills: block("training_session", t("blocks.sessions.trail_hills"), sport: "trail", session_type: "hill_repeats",
                           exercises: rows(@exercises[:hill_repeats], sets: 6, rest_seconds: 120, intensity: "RPE 8")),
        gym_upper: block("training_session", t("blocks.sessions.gym_upper"), sport: "gym", session_type: "strength",
                         exercises: rows(named_exercises("Press banca con mancuernas", "Remo sentado en polea",
                                                         "Press de hombros en máquina", "Curl martillo con mancuernas"),
                                         sets: 3, reps: "8-10", rest_seconds: 90)),
        gym_lower: block("training_session", t("blocks.sessions.gym_lower"), sport: "gym", session_type: "strength",
                         exercises: rows(@exercises[:bulgarian_split],
                                         named_exercises("Hip thrust con barra", "Curl femoral en máquina", "Press Pallof"),
                                         sets: 4, reps: "8-10", rest_seconds: 90)),
        boxing_technique: block("training_session", t("blocks.sessions.boxing_technique"), sport: "boxing",
                                                    session_type: "bag_work",
                                                    exercises: rows(@exercises[:combo_bag], rounds: 6, duration_seconds: 180, rest_seconds: 60)),
        boxing_sparring: block("training_session", t("blocks.sessions.boxing_sparring"), sport: "boxing",
                                                   session_type: "sparring",
                                                   exercises: rows(@exercises[:shadow_rounds], rounds: 5, duration_seconds: 180, rest_seconds: 45)),
        padel_technique: block("training_session", t("blocks.sessions.padel_technique"), sport: "padel",
                                                   session_type: "technique",
                                                   exercises: rows(@exercises[:bandeja_wall], sets: 4, reps: "12", rest_seconds: 45)),
        padel_conditioning: block("training_session", t("blocks.sessions.padel_conditioning"), sport: "padel",
                                                      session_type: "conditioning",
                                                      exercises: rows(catalog_exercises("padel", 3), sets: 3, reps: "10", rest_seconds: 45)),
        hyrox_simulation: block("training_session", t("blocks.sessions.hyrox_simulation"), sport: "hyrox",
                                                    session_type: "simulation",
                                                    exercises: rows(@exercises[:sled_push], catalog_exercises("hyrox", 2),
                                                                    rounds: 4, distance_m: 50, rest_seconds: 60)),
        hyrox_strength: block("training_session", t("blocks.sessions.hyrox_strength"), sport: "hyrox",
                                                  session_type: "strength",
                                                  exercises: rows(named_exercises("Peso muerto con barra hexagonal", "Paseo del granjero",
                                                                                  "Remo con mancuerna a una mano"),
                                                                  sets: 4, reps: "8", rest_seconds: 90))
      }
    end

    # day_offset 0 is the Monday of the applied week.
    def build_weeks(sessions)
      {
        "gym" => week("gym", 0 => sessions[:gym_upper], 1 => sessions[:gym_lower],
                             3 => sessions[:gym_upper], 4 => sessions[:gym_lower]),
        "boxing" => week("boxing", 0 => sessions[:boxing_technique], 1 => sessions[:gym_lower],
                                   3 => sessions[:boxing_sparring], 5 => sessions[:boxing_technique]),
        "padel" => week("padel", 0 => sessions[:padel_technique], 2 => sessions[:padel_conditioning],
                                 5 => sessions[:padel_technique]),
        "hyrox" => week("hyrox", 0 => sessions[:hyrox_simulation], 1 => sessions[:hyrox_strength],
                                 3 => sessions[:hyrox_simulation], 5 => sessions[:hyrox_strength])
      }
    end

    def week(sport, days)
      slots = days.map { |offset, child| { child_block_id: child.id, day_offset: offset } }
      block("training_week", t("blocks.weeks.#{sport}"), sport: sport, slots: slots)
    end

    def program(sport, week)
      slots = Array.new(PROGRAM_WEEKS) { |index| { child_block_id: week.id, day_offset: index * 7 } }
      block("training_program", t("blocks.programs.#{sport}"), sport: sport, slots: slots)
    end

    # --- Nutrition blocks -----------------------------------------------

    def global_recipe(tag, offset)
      Recipe.global.published.where("tags @> ARRAY[?]::varchar[]", tag).order(:name).offset(offset).first ||
        @recipes.values.first
    end

    def build_nutrition
      block("meal", t("blocks.nutrition.breakfast"),
            recipes: [ { recipe_id: @recipes[:recovery_oats].id, meal_type: "breakfast" } ])
      training = day("training_day", breakfast: @recipes[:recovery_oats], lunch: @recipes[:carb_bowl],
                                     snack: global_recipe("snack", 0), dinner: @recipes[:fish_dinner])
      rest = day("rest_day", breakfast: global_recipe("breakfast", 0), lunch: @recipes[:lentil_stew],
                             snack: global_recipe("snack", 1), dinner: global_recipe("dinner", 0))
      slots = (0..6).map { |offset| { child_block_id: (offset.even? ? training : rest).id, day_offset: offset } }
      block("nutrition_week", t("blocks.nutrition.week"), slots: slots)
    end

    def day(name_key, **recipes)
      rows = recipes.map { |meal_type, recipe| { recipe_id: recipe.id, meal_type: meal_type.to_s } }
      block("nutrition_day", t("blocks.nutrition.#{name_key}"), recipes: rows)
    end
  end
end
