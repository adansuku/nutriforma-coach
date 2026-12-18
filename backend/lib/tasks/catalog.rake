# frozen_string_literal: true

require Rails.root.join("lib/catalog/recipe_data")
require Rails.root.join("lib/catalog/exercise_data")

# Idempotent catalog seed: foods, exercises, recipes. See NUTRI-007.
# NUTRI-027 widened it (meal slots, variants, instructions): data in lib/catalog/.
# Curated by hand (macros per 100g from common nutrition references), not an
# automated USDA import — kept dependency-free for dev/CI. `source: "own"`
# reflects that manual curation, not an external data source.
# Provisional catalog photography (NUTRI-011). Unsplash licence, 16:9 crop,
# same small pool for every item until the brand template exists. Licence and
# item → photo map: docs/08-diseno/imagenes.md.
module CatalogImagePool
  BASE = "https://images.unsplash.com"
  CREDIT = "Unsplash"
  WIDTH = 1600
  HEIGHT = 900

  PHOTOS = {
    food_bowl: "photo-1512621776951-a57141f2eefd",
    food_plate: "photo-1546069901-ba9599a7e63c",
    food_breakfast: "photo-1540189549336-e6e99c3679fe",
    ex_cardio: "photo-1483721310020-03333e577078",
    ex_strength: "photo-1552674605-db6ffd4facb5",
    ex_home: "photo-1571019613454-1cb2f99b2d8b",
    ex_gym: "photo-1534438327276-14e5300c3a48"
  }.freeze

  def self.url(key)
    "#{BASE}/#{PHOTOS.fetch(key)}?w=#{WIDTH}&h=#{HEIGHT}&fit=crop"
  end

  # Breakfast and fermented snacks read better with the breakfast photo; bowls
  # and legumes with the bowl; the rest are main plates.
  def self.for_recipe(tags)
    tags = Array(tags)
    return :food_breakfast if (tags & %w[prebiotic fermented]).any?
    return :food_bowl if (tags & %w[high_fiber plant_diversity]).any?

    :food_plate
  end

  # Technique drills (boxing, padel, swimming… NUTRI-049) share the
  # "strength and mobility" photo until per-sport photography exists.
  def self.for_exercise(attrs)
    return :ex_cardio if attrs[:type] == "cardio"
    return :ex_strength if %w[mobility technique].include?(attrs[:type])

    attrs[:equipment] == "gym" ? :ex_gym : :ex_home
  end

  # Refreshes stock photos (including ones picked by hand in the admin) but
  # never overwrites our own or AI images. A record with no photo has no
  # origin, so it is refilled on the next seed.
  def self.assign(record, key)
    return if record.image_origin.present? && record.image_origin != "stock"

    record.image_url = url(key)
    record.image_origin = "stock"
    record.image_credit = CREDIT
  end
end

namespace :catalog do
  # NUTRI-022: allergens per food, keyed by name — a separate map (not
  # another tuple column) so most rows stay untouched and the mapping
  # reads as what it is: which of Profile::ALLERGIES each food carries.
  # Only direct allergens of the food itself; a recipe's allergens are the
  # union of its ingredients' (see Rules::RecipeFilter).
  ALLERGENS_BY_FOOD = {
    "Huevo" => %w[huevo],
    "Huevo cocido" => %w[huevo],
    "Salmón" => %w[marisco], # includes fish/seafood under the single "marisco" bucket, see Profile::ALLERGIES
    "Atún al natural" => %w[marisco],
    "Gambas" => %w[marisco],
    "Merluza" => %w[marisco],
    "Yogur natural" => %w[lactosa],
    "Kéfir" => %w[lactosa],
    "Leche semidesnatada" => %w[lactosa],
    "Queso fresco" => %w[lactosa],
    "Requesón" => %w[lactosa],
    "Almendras" => %w[frutos_secos],
    "Nueces" => %w[frutos_secos],
    "Avena (copos)" => %w[gluten],
    "Pasta (cocida)" => %w[gluten],
    "Pan integral" => %w[gluten],
    "Copos de avena instantáneos" => %w[gluten],
    "Pan de centeno" => %w[gluten]
  }.freeze

  desc "Seed base foods (macros per 100g)"
  task foods: :environment do
    foods = [
      # name, kcal, protein, carbs, fat, fiber (per 100g)
      [ "Huevo", 143, 12.6, 0.7, 9.5, 0.0 ],
      [ "Pechuga de pollo", 165, 31.0, 0.0, 3.6, 0.0 ],
      [ "Pavo (pechuga)", 135, 29.0, 0.0, 1.0, 0.0 ],
      [ "Ternera magra", 158, 26.0, 0.0, 5.4, 0.0 ],
      [ "Atún al natural", 116, 25.5, 0.0, 1.0, 0.0 ],
      [ "Salmón", 208, 20.4, 0.0, 13.4, 0.0 ],
      [ "Tofu", 76, 8.1, 1.9, 4.8, 0.3 ],
      [ "Arroz blanco (cocido)", 130, 2.7, 28.2, 0.3, 0.4 ],
      [ "Arroz integral (cocido)", 111, 2.6, 23.0, 0.9, 1.8 ],
      [ "Avena (copos)", 389, 16.9, 66.3, 6.9, 10.6 ],
      [ "Pasta (cocida)", 158, 5.8, 30.9, 0.9, 1.8 ],
      [ "Patata (cocida)", 87, 1.9, 20.1, 0.1, 1.8 ],
      [ "Pan integral", 247, 13.0, 41.0, 3.4, 7.0 ],
      [ "Quinoa (cocida)", 120, 4.4, 21.3, 1.9, 2.8 ],
      [ "Lentejas (cocidas)", 116, 9.0, 20.1, 0.4, 7.9 ],
      [ "Garbanzos (cocidos)", 164, 8.9, 27.4, 2.6, 7.6 ],
      [ "Alubias blancas (cocidas)", 127, 8.7, 23.0, 0.5, 6.3 ],
      [ "Brócoli", 34, 2.8, 6.6, 0.4, 2.6 ],
      [ "Espinacas", 23, 2.9, 3.6, 0.4, 2.2 ],
      [ "Zanahoria", 41, 0.9, 9.6, 0.2, 2.8 ],
      [ "Calabacín", 17, 1.2, 3.1, 0.3, 1.0 ],
      [ "Pimiento rojo", 31, 1.0, 6.0, 0.3, 2.1 ],
      [ "Tomate", 18, 0.9, 3.9, 0.2, 1.2 ],
      [ "Cebolla", 40, 1.1, 9.3, 0.1, 1.7 ],
      [ "Ajo", 149, 6.4, 33.1, 0.5, 2.1 ],
      [ "Puerro", 61, 1.5, 14.2, 0.3, 1.8 ],
      [ "Plátano", 89, 1.1, 22.8, 0.3, 2.6 ],
      [ "Manzana", 52, 0.3, 13.8, 0.2, 2.4 ],
      [ "Fresas", 32, 0.7, 7.7, 0.3, 2.0 ],
      [ "Arándanos", 57, 0.7, 14.5, 0.3, 2.4 ],
      [ "Aguacate", 160, 2.0, 8.5, 14.7, 6.7 ],
      [ "Yogur natural", 61, 3.5, 4.7, 3.3, 0.0 ],
      [ "Kéfir", 41, 3.3, 4.5, 1.0, 0.0 ],
      [ "Leche semidesnatada", 46, 3.3, 4.8, 1.6, 0.0 ],
      [ "Queso fresco", 98, 11.0, 3.4, 4.3, 0.0 ],
      [ "Chucrut", 19, 0.9, 4.3, 0.1, 2.9 ],
      [ "Kimchi", 15, 1.1, 2.4, 0.5, 1.6 ],
      [ "Aceite de oliva virgen extra", 884, 0.0, 0.0, 100.0, 0.0 ],
      [ "Almendras", 579, 21.2, 21.6, 49.9, 12.5 ],
      [ "Nueces", 654, 15.2, 13.7, 65.2, 6.7 ],
      [ "Semillas de chía", 486, 16.5, 42.1, 30.7, 34.4 ],
      [ "Miel", 304, 0.3, 82.4, 0.0, 0.2 ],
      [ "Cacao puro en polvo", 228, 19.6, 57.9, 13.7, 33.2 ],
      [ "Té verde (infusión)", 1, 0.2, 0.0, 0.0, 0.0 ],
      [ "Huevo cocido", 155, 12.6, 1.1, 10.6, 0.0 ],
      [ "Gambas", 99, 20.9, 0.2, 1.7, 0.0 ],
      [ "Merluza", 86, 17.8, 0.0, 1.3, 0.0 ],
      [ "Requesón", 98, 11.1, 3.4, 4.3, 0.0 ],
      [ "Miso", 199, 12.8, 25.4, 6.0, 5.4 ],
      [ "Tempeh", 192, 20.3, 7.6, 10.8, 9.0 ],
      [ "Kombucha", 27, 0.0, 6.8, 0.0, 0.0 ],
      [ "Copos de avena instantáneos", 379, 13.5, 67.7, 6.5, 9.7 ],
      [ "Pan de centeno", 219, 8.5, 45.8, 1.1, 5.8 ],
      [ "Boniato (cocido)", 90, 2.0, 20.7, 0.1, 3.3 ]
    ].freeze
    foods += Catalog::RecipeData::FOODS

    foods.each do |name, kcal, protein, carbs, fat, fiber|
      food = Food.global.find_or_initialize_by(name: name)
      food.assign_attributes(
        kcal_100g: kcal, protein_100g: protein, carbs_100g: carbs,
        fat_100g: fat, fiber_100g: fiber, source: "own", status: "published",
        allergens: ALLERGENS_BY_FOOD.merge(Catalog::RecipeData::FOOD_ALLERGENS).fetch(name, [])
      )
      food.save!
      # NUTRI-045: private library recipes may use this global food.
      Library::RecomputeRecipeMacros.for_food(food) if food.saved_change_to_macros?
    end

    puts "catalog:foods — #{Food.global.published.count} published foods"
  end

  desc "Sync the sports catalog from config/sports.yml (NUTRI-049) — idempotent"
  task sports: :environment do
    SportCatalog.sync!
    puts "catalog:sports — #{Sport.active.count} active sports"
  end

  desc "Seed base exercises (strength coverage across level x equipment + cardio/mobility variety)"
  task exercises: %i[environment sports] do
    levels = %w[beginner intermediate advanced]
    equipments = %w[home gym]
    muscle_groups = %w[legs chest back shoulders arms core]

    # 6 strength exercises per (level, equipment) combo — one per muscle group —
    # so TrainingPlanBuilder always has >= 5 candidates for any athlete.
    strength_by_combo = {
      "home" => {
        "legs" => "Sentadilla a una pierna",
        "chest" => "Flexiones",
        "back" => "Remo invertido con toalla",
        "shoulders" => "Press pike",
        "arms" => "Fondos en silla",
        "core" => "Plancha"
      },
      "gym" => {
        "legs" => "Sentadilla con barra",
        "chest" => "Press banca",
        "back" => "Remo con barra",
        "shoulders" => "Press militar",
        "arms" => "Curl de bíceps con mancuernas",
        "core" => "Rueda abdominal"
      }
    }.freeze

    level_suffix = { "beginner" => "(iniciación)", "intermediate" => "(intermedio)", "advanced" => "(avanzado)" }.freeze

    strength_exercises = levels.flat_map do |level|
      equipments.flat_map do |equipment|
        muscle_groups.map do |mg|
          base_name = strength_by_combo[equipment][mg]
          {
            name: "#{base_name} #{level_suffix[level]}",
            type: "strength", muscle_group: mg, equipment: equipment, level: level, sport: "strength"
          }
        end
      end
    end

    strength_variants = levels.flat_map do |level|
      equipments.flat_map do |equipment|
        muscle_groups.map do |mg|
          {
            name: "#{Catalog::ExerciseData::STRENGTH_VARIANTS[equipment][mg]} #{level_suffix[level]}",
            type: "strength", muscle_group: mg, equipment: equipment, level: level, sport: "strength"
          }
        end
      end
    end

    cardio_mobility_exercises = [
      { name: "Carrera continua", type: "cardio", muscle_group: "full_body", equipment: nil, level: nil, sport: "road" },
      { name: "Series en pista", type: "cardio", muscle_group: "full_body", equipment: nil, level: "advanced", sport: "road" },
      { name: "Bicicleta estática", type: "cardio", muscle_group: "legs", equipment: "gym", level: nil, sport: "general" },
      { name: "Comba (jump rope)", type: "cardio", muscle_group: "full_body", equipment: "home", level: nil, sport: "general" },
      { name: "Trail suave", type: "cardio", muscle_group: "full_body", equipment: nil, level: "beginner", sport: "trail" },
      { name: "Remo (máquina)", type: "cardio", muscle_group: "back", equipment: "gym", level: nil, sport: "general" },
      { name: "Movilidad de cadera", type: "mobility", muscle_group: "legs", equipment: nil, level: nil, sport: "general" },
      { name: "Movilidad de hombro", type: "mobility", muscle_group: "shoulders", equipment: nil, level: nil, sport: "general" },
      { name: "Estiramientos post-entreno", type: "mobility", muscle_group: "full_body", equipment: nil, level: nil, sport: "general" },
      { name: "Yoga suave", type: "mobility", muscle_group: "full_body", equipment: "home", level: "beginner", sport: "general" }
    ]

    # NUTRI-049: 3 sample exercises per sport the engine doesn't plan yet, so
    # coaches see the catalog beyond running/strength. `metrics` must be a
    # subset of the sport's metrics (config/sports.yml). Not engine
    # candidates: GenerateTrainingPlan filters by engine-supported sport.
    sport_exercises = [
      { name: "Saco: combinaciones 1-2-3", type: "technique", muscle_group: "full_body", equipment: "gym", level: nil,
        sport: "boxing", metrics: %w[rounds work_seconds rest_seconds] },
      { name: "Sombra (shadow boxing)", type: "technique", muscle_group: "full_body", equipment: nil, level: "beginner",
        sport: "boxing", metrics: %w[rounds work_seconds rest_seconds] },
      { name: "Comba de boxeador", type: "cardio", muscle_group: "full_body", equipment: "home", level: nil,
        sport: "boxing", metrics: %w[rounds work_seconds rest_seconds heart_rate_zone] },
      { name: "Pádel: bandeja y víbora", type: "technique", muscle_group: "shoulders", equipment: nil, level: "intermediate",
        sport: "padel", metrics: %w[sets reps rest_seconds] },
      { name: "Pádel: desplazamientos laterales", type: "cardio", muscle_group: "legs", equipment: nil, level: nil,
        sport: "padel", metrics: %w[sets duration_minutes rest_seconds] },
      { name: "Pádel: movilidad de muñeca y hombro", type: "mobility", muscle_group: "shoulders", equipment: nil, level: nil,
        sport: "padel", metrics: %w[sets reps] },
      { name: "Hyrox: sled push", type: "strength", muscle_group: "legs", equipment: "gym", level: nil,
        sport: "hyrox", metrics: %w[distance_m weight_kg rest_seconds] },
      { name: "Hyrox: wall balls", type: "strength", muscle_group: "full_body", equipment: "gym", level: nil,
        sport: "hyrox", metrics: %w[reps weight_kg rounds] },
      { name: "Hyrox: SkiErg", type: "cardio", muscle_group: "full_body", equipment: "gym", level: nil,
        sport: "hyrox", metrics: %w[distance_m duration_minutes rpe] },
      { name: "CrossFit: thrusters", type: "strength", muscle_group: "full_body", equipment: "gym", level: "intermediate",
        sport: "crossfit", metrics: %w[reps weight_kg rounds] },
      { name: "CrossFit: burpees", type: "cardio", muscle_group: "full_body", equipment: "home", level: nil,
        sport: "crossfit", metrics: %w[reps rounds duration_minutes] },
      { name: "CrossFit: técnica de kipping", type: "technique", muscle_group: "back", equipment: "gym", level: "advanced",
        sport: "crossfit", metrics: %w[reps rounds rest_seconds] },
      { name: "Ciclismo: rodaje en zona 2", type: "cardio", muscle_group: "legs", equipment: nil, level: nil,
        sport: "cycling", metrics: %w[duration_minutes heart_rate_zone] },
      { name: "Ciclismo: intervalos de umbral", type: "cardio", muscle_group: "legs", equipment: nil, level: "intermediate",
        sport: "cycling", metrics: %w[duration_minutes power_watts rpe] },
      { name: "Ciclismo: pedaleo a una pierna", type: "technique", muscle_group: "legs", equipment: nil, level: nil,
        sport: "cycling", metrics: %w[duration_minutes rpe] },
      { name: "Natación: drills de crol", type: "technique", muscle_group: "full_body", equipment: nil, level: nil,
        sport: "swimming", metrics: %w[distance_m sets rest_seconds] },
      { name: "Natación: series de 100 m", type: "cardio", muscle_group: "full_body", equipment: nil, level: "intermediate",
        sport: "swimming", metrics: %w[distance_m sets rest_seconds pace] },
      { name: "Natación: nado continuo suave", type: "cardio", muscle_group: "full_body", equipment: nil, level: "beginner",
        sport: "swimming", metrics: %w[distance_m pace rpe] }
    ]

    all = strength_exercises + strength_variants + cardio_mobility_exercises + sport_exercises +
          Catalog::ExerciseData::EXTRA
    all.each do |attrs|
      exercise = Exercise.global.find_or_initialize_by(name: attrs[:name])
      exercise.assign_attributes(attrs.merge(status: "published"))
      # Steps are only filled in when empty: a coach's edit in the admin wins.
      exercise.instructions = Catalog::ExerciseData.steps_for(attrs[:name]) if exercise.instructions.blank?
      CatalogImagePool.assign(exercise, CatalogImagePool.for_exercise(attrs))
      exercise.save!
    end

    puts "catalog:exercises — #{Exercise.global.published.count} published " \
         "(#{Exercise.global.published.where(type: 'strength').count} strength)"
  end

  desc "Seed base recipes (wide kcal range + ingredients from catalog:foods)"
  task recipes: :environment do
    # name, kcal, protein, carbs, fat, fiber_g, tags, ingredients: [[food_name, quantity_g], ...]
    recipes = [
      [ "Yogur con frutos rojos y almendras", 220, 10.0, 22.0, 10.0, 5.0, %w[vegetarian high_fiber prebiotic],
       [ [ "Yogur natural", 150 ], [ "Arándanos", 60 ], [ "Almendras", 15 ] ] ],
      [ "Kéfir con avena y plátano", 320, 13.0, 52.0, 7.0, 8.0, %w[vegetarian fermented prebiotic],
       [ [ "Kéfir", 200 ], [ "Avena (copos)", 50 ], [ "Plátano", 100 ] ] ],
      [ "Tostada de aguacate y huevo", 380, 18.0, 24.0, 24.0, 8.0, %w[vegetarian high_fiber],
       [ [ "Pan integral", 60 ], [ "Aguacate", 80 ], [ "Huevo cocido", 50 ] ] ],
      [ "Tortilla de espinacas", 290, 20.0, 4.0, 21.0, 3.0, %w[vegetarian gluten_free],
       [ [ "Huevo", 150 ], [ "Espinacas", 80 ], [ "Aceite de oliva virgen extra", 10 ] ] ],
      [ "Porridge de avena con miel y nueces", 410, 13.0, 58.0, 14.0, 9.0, %w[vegetarian high_fiber],
       [ [ "Avena (copos)", 70 ], [ "Leche semidesnatada", 200 ], [ "Miel", 15 ], [ "Nueces", 15 ] ] ],
      [ "Bol de requesón con manzana y canela", 240, 15.0, 28.0, 6.0, 4.0, %w[vegetarian high_fiber],
       [ [ "Requesón", 150 ], [ "Manzana", 120 ], [ "Miel", 10 ] ] ],

      [ "Pollo con arroz y brócoli", 520, 42.0, 55.0, 12.0, 4.0, %w[gluten_free lactose_free],
       [ [ "Pechuga de pollo", 180 ], [ "Arroz blanco (cocido)", 200 ], [ "Brócoli", 150 ], [ "Aceite de oliva virgen extra", 10 ] ] ],
      [ "Salmón al horno con boniato", 560, 32.0, 40.0, 28.0, 6.0, %w[gluten_free lactose_free polyphenols],
       [ [ "Salmón", 180 ], [ "Boniato (cocido)", 200 ], [ "Espinacas", 80 ] ] ],
      [ "Lentejas estofadas con verduras", 430, 22.0, 62.0, 8.0, 16.0, %w[vegetarian vegan high_fiber plant_diversity],
       [ [ "Lentejas (cocidas)", 250 ], [ "Zanahoria", 60 ], [ "Cebolla", 40 ], [ "Tomate", 60 ], [ "Aceite de oliva virgen extra", 10 ] ] ],
      [ "Garbanzos con espinacas y comino", 470, 20.0, 60.0, 15.0, 14.0, %w[vegetarian vegan high_fiber plant_diversity],
       [ [ "Garbanzos (cocidos)", 250 ], [ "Espinacas", 100 ], [ "Cebolla", 40 ], [ "Aceite de oliva virgen extra", 12 ] ] ],
      [ "Pasta integral con atún y tomate", 540, 35.0, 65.0, 12.0, 6.0, %w[lactose_free],
       [ [ "Pasta (cocida)", 220 ], [ "Atún al natural", 120 ], [ "Tomate", 100 ], [ "Ajo", 5 ] ] ],
      [ "Merluza con patata y verduras", 400, 30.0, 42.0, 10.0, 5.0, %w[gluten_free lactose_free],
       [ [ "Merluza", 180 ], [ "Patata (cocida)", 200 ], [ "Calabacín", 100 ] ] ],
      [ "Tofu salteado con quinoa y verduras", 480, 22.0, 55.0, 18.0, 9.0, %w[vegetarian vegan plant_diversity],
       [ [ "Tofu", 150 ], [ "Quinoa (cocida)", 180 ], [ "Pimiento rojo", 80 ], [ "Calabacín", 80 ] ] ],
      [ "Ternera con puré de patata", 610, 38.0, 45.0, 26.0, 4.0, %w[gluten_free lactose_free],
       [ [ "Ternera magra", 180 ], [ "Patata (cocida)", 250 ], [ "Zanahoria", 60 ] ] ],
      [ "Gambas al ajillo con arroz", 490, 28.0, 58.0, 14.0, 3.0, %w[gluten_free lactose_free],
       [ [ "Gambas", 150 ], [ "Arroz blanco (cocido)", 200 ], [ "Ajo", 8 ], [ "Aceite de oliva virgen extra", 12 ] ] ],
      [ "Pavo al horno con boniato y espinacas", 500, 36.0, 44.0, 14.0, 6.0, %w[gluten_free lactose_free],
       [ [ "Pavo (pechuga)", 180 ], [ "Boniato (cocido)", 180 ], [ "Espinacas", 100 ] ] ],
      [ "Tempeh salteado con arroz integral", 520, 26.0, 60.0, 17.0, 8.0, %w[vegetarian vegan plant_diversity],
       [ [ "Tempeh", 150 ], [ "Arroz integral (cocido)", 200 ], [ "Pimiento rojo", 80 ] ] ],
      [ "Alubias blancas con verduras", 440, 20.0, 58.0, 10.0, 13.0, %w[vegetarian vegan high_fiber plant_diversity],
       [ [ "Alubias blancas (cocidas)", 250 ], [ "Puerro", 60 ], [ "Zanahoria", 60 ], [ "Tomate", 60 ] ] ],

      [ "Kimchi con arroz y huevo", 380, 15.0, 55.0, 10.0, 4.0, %w[fermented gluten_free lactose_free],
       [ [ "Kimchi", 80 ], [ "Arroz blanco (cocido)", 200 ], [ "Huevo cocido", 50 ] ] ],
      [ "Bol de quinoa con aguacate y huevo", 460, 18.0, 40.0, 25.0, 8.0, %w[vegetarian gluten_free high_fiber],
       [ [ "Quinoa (cocida)", 180 ], [ "Aguacate", 80 ], [ "Huevo cocido", 100 ] ] ],

      [ "Puñado de almendras y arándanos", 190, 5.0, 16.0, 12.0, 4.0, %w[vegetarian vegan gluten_free polyphenols],
       [ [ "Almendras", 20 ], [ "Arándanos", 60 ] ] ],
      [ "Yogur con miel y nueces", 230, 8.0, 20.0, 13.0, 2.0, %w[vegetarian gluten_free],
       [ [ "Yogur natural", 150 ], [ "Miel", 15 ], [ "Nueces", 15 ] ] ],
      [ "Manzana con almendras", 170, 4.0, 18.0, 9.0, 5.0, %w[vegetarian vegan gluten_free lactose_free],
       [ [ "Manzana", 120 ], [ "Almendras", 15 ] ] ],
      [ "Kombucha con fresas", 90, 0.5, 20.0, 0.2, 2.0, %w[vegan gluten_free lactose_free fermented],
       [ [ "Kombucha", 250 ], [ "Fresas", 100 ] ] ],
      [ "Requesón con miel y nueces", 250, 14.0, 20.0, 12.0, 1.0, %w[vegetarian gluten_free],
       [ [ "Requesón", 150 ], [ "Miel", 12 ], [ "Nueces", 15 ] ] ],
      [ "Chucrut con queso fresco", 150, 12.0, 8.0, 8.0, 3.0, %w[vegetarian gluten_free fermented],
       [ [ "Chucrut", 100 ], [ "Queso fresco", 80 ] ] ],
      [ "Tostada de miso y aguacate", 260, 9.0, 22.0, 15.0, 5.0, %w[vegetarian fermented],
       [ [ "Pan de centeno", 50 ], [ "Miso", 20 ], [ "Aguacate", 60 ] ] ],
      [ "Batido de plátano y avena", 310, 10.0, 55.0, 6.0, 6.0, %w[vegetarian high_fiber],
       [ [ "Plátano", 120 ], [ "Leche semidesnatada", 200 ], [ "Avena (copos)", 30 ] ] ]
    ].freeze

    # NUTRI-027: the original recipes keep their hand-entered macros and gain
    # their meal-slot tags; the new ones get macros computed from ingredients.
    recipes = recipes.map do |name, kcal, protein, carbs, fat, fiber_g, tags, ingredients|
      [ name, kcal, protein, carbs, fat, fiber_g, tags | Catalog::RecipeData::SLOTS.fetch(name), ingredients ]
    end
    foods_by_name = Food.global.index_by(&:name)
    recipes += Catalog::RecipeData::NEW.map do |name, tags, ingredients|
      macros = Nutrition::RecipeMacros.new(
        base_servings: 1,
        ingredients: ingredients.map do |food_name, grams|
          food = foods_by_name.fetch(food_name)
          { kcal_100g: food.kcal_100g, protein_100g: food.protein_100g, carbs_100g: food.carbs_100g,
            fat_100g: food.fat_100g, fiber_100g: food.fiber_100g, quantity_g: grams }
        end
      ).call
      [ name, macros.kcal, macros.protein, macros.carbs, macros.fat, macros.fiber_g, tags, ingredients ]
    end

    recipes.each do |name, kcal, protein, carbs, fat, fiber_g, tags, ingredients|
      recipe = Recipe.global.find_or_initialize_by(name: name)
      recipe.assign_attributes(
        base_servings: 1, kcal: kcal, protein: protein, carbs: carbs, fat: fat,
        fiber_g: fiber_g, tags: tags, status: "published"
      )
      # Steps are only filled in when empty: a coach's edit in the admin wins.
      recipe.instructions = Catalog::RecipeData::STEPS.fetch(name) if recipe.instructions.blank?
      CatalogImagePool.assign(recipe, CatalogImagePool.for_recipe(tags))
      recipe.save!

      ingredients.each do |food_name, quantity_g|
        food = Food.global.find_by!(name: food_name)
        rf = RecipeFood.find_or_initialize_by(recipe: recipe, food: food)
        rf.quantity_g = quantity_g
        rf.save!
      end
    end

    puts "catalog:recipes — #{Recipe.global.published.count} published " \
         "(kcal range #{Recipe.global.published.minimum(:kcal)}-#{Recipe.global.published.maximum(:kcal)}), " \
         "#{RecipeFood.count} recipe_foods"
  end

  desc "Seed the full catalog (sports, foods, exercises, recipes) — idempotent"
  task seed: %i[sports foods exercises recipes]
end
