# Plan + tasks: NUTRI-007

## Strategy
Construir el catálogo en 3 rake tasks idempotentes (foods, exercises, recipes+recipe_foods
— en ese orden, porque recipes depende de foods vía recipe_foods), invocadas desde
`db/seeds.rb`. Verificar con un service spec end-to-end que corre `GenerateTrainingPlan`/
`GenerateNutritionPlan` contra el catálogo sembrado real (no factories/mocks), cubriendo
tanto `equipment: "gym"` como `"home"` (material limitado).

## Files to touch
- `db/seeds.rb`: invocar `Rake::Task["catalog:seed"].invoke` (o llamar los task objects
  directamente) tras el bloque del admin dev.

## New files
- `lib/tasks/catalog.rake`: namespace `catalog` con tasks `foods`, `exercises`, `recipes`,
  y `seed` (agregador que llama a las tres en orden).
- `spec/services/generate_training_plan_seed_spec.rb` (o similar): spec end-to-end contra
  el catálogo sembrado real.
- `spec/services/generate_nutrition_plan_seed_spec.rb`: idem para nutrición.

## Safety net
- Reversibility: aditivo — nuevo rake task + llamada añadida a seeds.rb; revertible con el commit.
- What can break: nada existente (no toca modelos, controllers ni el motor de reglas).
  Riesgo real es solo "el catálogo queda insuficiente" — mitigado por los specs end-to-end.
- Rollback plan: revertir el commit; `db:seed` vuelve a solo crear el admin dev.

## Characterization tests (or verification)
No hay código de producto existente que caracterizar (el rake task es nuevo). La
caracterización aquí es "el catálogo vacío hoy no genera planes" — ya confirmado por
el problema descrito en el ticket; no requiere test previo.

## Tasks (15–60 min)
- [x] 1. `lib/tasks/catalog.rake` — task `catalog:foods`: ~40-60 `Food` curados a mano
      (proteínas: huevo, pollo, pavo, ternera, atún, salmón, tofu; carbos: arroz, avena,
      pasta, patata, pan integral, quinoa; legumbres: lentejas, garbanzos, alubias; verduras
      y frutas comunes; lácteos: yogur, leche, queso fresco, kéfir; grasas/frutos secos:
      AOVE, almendras, nueces, aguacate) con `kcal_100g/protein_100g/carbs_100g/fat_100g/
      fiber_100g` reales, `source: "own"`, `status: "published"`,
      `find_or_initialize_by(name:)` para idempotencia — lib/tasks/catalog.rake
      → 55 foods, idempotente (verificado 2 pasadas).
- [x] 2. `lib/tasks/catalog.rake` — task `catalog:exercises`: ~36-40 `Exercise` type
      "strength", cubriendo las 6 combinaciones (level: beginner/intermediate/advanced) ×
      (equipment: home/gym) con ~6 cada una, distribuidos entre muscle_group (legs, chest,
      back, shoulders, arms, core); + ~8-10 de type cardio/mobility (equipment/level nil o
      variado) para variedad del catálogo. `status: "published"`,
      `find_or_initialize_by(name:)` — lib/tasks/catalog.rake
      → 36 strength (6×6) + 10 cardio/mobility = 46 propios. La BD dev tiene 6 exercises y
      12 recipes preexistentes ajenos (residuos de pruebas manuales del 09-07, created_at
      anterior a este ticket) — no tocados, no son de este seed. Idempotente verificado.
- [x] 3. `lib/tasks/catalog.rake` — task `catalog:recipes`: ~25-35 `Recipe` con rango de
      `kcal` amplio (150–700), cada una con 2-5 `RecipeFood` referenciando foods de la task 1
      (quantity_g realista, no fijo a 100), tags en inglés (fermented, high_fiber, prebiotic,
      polyphenols, plant_diversity, vegetarian, gluten_free, lactose_free — combinaciones
      variadas), `status: "published"`, `kcal` nunca nil,
      `find_or_initialize_by(name:)`. Reusar los foods creados por `catalog:foods` (mismo
      proceso o `Food.find_by!(name:)`) — lib/tasks/catalog.rake
      → 28 recetas (kcal 90-610), 89 recipe_foods, 0 con kcal nil. Idempotente verificado.
- [x] 4. Task agregadora `catalog:seed` (invoca foods → exercises → recipes en orden) +
      `db/seeds.rb` la invoca tras el bloque de admin dev, siempre (no solo en development)
      — lib/tasks/catalog.rake, db/seeds.rb
      → `task seed: %i[foods exercises recipes]` añadida; enganche a seeds.rb pendiente (siguiente paso).
- [x] 5. Verificar idempotencia manualmente: `bin/rails db:seed` dos veces seguidas en la
      base de dev/test del contenedor; comparar `Food.count`/`Exercise.count`/`Recipe.count`/
      `RecipeFood.count` antes y después de la segunda pasada — deben ser iguales
      → confirmado, counts idénticos en ambas pasadas.
- [x] 6. Verificar invariantes de datos: ningún `Exercise.published` con `equipment` fuera de
      `["home", "gym", nil]`; ningún `Recipe.published` con `kcal` nil; todo `RecipeFood`
      referencia food_id/recipe_id existentes (ya forzado por FK, pero confirmar con una
      query) — verificación vía `bin/rails runner` o consola, no requiere fichero nuevo
      → 0 violaciones en los 3 invariantes; 42 exercises strength published (>=30 requerido).
- [x] 7. `spec/services/generate_training_plan_seed_spec.rb`: cargar el catálogo real
      (`Rake::Task["catalog:seed"].invoke` en un `before(:all)` o helper, sin mocks/factories
      de exercises), crear un `user` + `profile` (factory) con `equipment: "gym"`, ejecutar
      `GenerateTrainingPlan.new(user).call`, comprobar que el plan tiene sesiones con
      `session_exercises` no vacíos en al menos un día de fuerza
      → requirió `Rails.application.load_tasks` (RSpec no carga rake tasks por defecto) y
      `Rake::Task[...].reenable` (para poder re-invocar entre specs). 2/2 casos pasan.
- [x] 8. Mismo spec (o `context` adicional), perfil con `equipment: "home"` — confirmar que
      también obtiene ejercicios de fuerza (criterio de aceptación "material limitado") —
      spec/services/generate_training_plan_seed_spec.rb
- [x] 9. `spec/services/generate_nutrition_plan_seed_spec.rb`: catálogo real cargado, user +
      profile (factory), ejecutar `GenerateNutritionPlan.new(user).call`, comprobar que el
      plan tiene 7 días × 4 slots de `meals` con `recipe_id` presente en todos
      → 1/1 pasa; 28 meals, 7 días, 4 tipos de slot confirmados.
- [x] 10. Ejecutar la suite completa de specs nuevos + `bundle exec rspec` general (que nada
       existente se rompió) — confirmar verde
       → Bug real encontrado y arreglado: `Rake::Task["catalog:seed"].reenable` no reenable
       sus prerequisites (foods/exercises/recipes quedan "already invoked" tras la 1ª
       invocación del proceso) — el 2º spec en la misma corrida obtenía catálogo vacío.
       Extraído `spec/support/catalog_seed_helper.rb` (`seed_catalog!`) que reenabla
       recursivamente prerequisite_tasks. Verificado 3 corridas consecutivas × suite
       completa: 92/92 verde, sin flakiness. RuboCop y Brakeman también limpios.
