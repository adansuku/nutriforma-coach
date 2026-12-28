<!-- Keep this spec ≤ 60 lines. Bullets and tables, not prose. It's loaded on every nova-build turn. -->
# NUTRI-007: Seed del catálogo (alimentos, recetas, ejercicios)

## Story
Como equipo, quiero un catálogo semilla suficiente para generar planes realistas en desarrollo/demo, para que "auto-generar plan" (NUTRI-001) sea demostrable de punta a punta.

## Goal
`bin/rails db:seed` deja un catálogo `published` con el que se genera un plan de entreno y uno de nutrición completos, para cualquier perfil (incluido material limitado).

## Context
`db/seeds.rb` solo crea el admin dev. `Exercise.published`/`Recipe.published` están vacías → `GenerateTrainingPlan`/`GenerateNutritionPlan` no tienen candidatos. No hay rake task de catálogo (`lib/tasks/` vacío salvo `.keep`).

## Scope
### In scope
- Alimentos (`Food`): ~40-60 curados a mano (huevo, pollo, arroz, avena, verduras/frutas comunes, legumbres, lácteos, frutos secos), macros reales por 100g, `source: "own"`, `status: "published"`.
- Recetas (`Recipe` + `RecipeFood`): cubriendo variedad de `kcal` (desde ~150 hasta ~700) para que `NutritionPlanBuilder#closest_recipe` tenga opciones en todos los slots (breakfast/lunch/dinner/snack × slot_share 0.10–0.35 sobre targets ~1800–3500 kcal). Tags en inglés (`fermented`, `high_fiber`, `prebiotic`, `polyphenols`, `plant_diversity`, + dieta: `vegetarian`, `gluten_free`, `lactose_free`), alineado con la factory existente. `kcal` nunca nil.
- Ejercicios (`Exercise`): cobertura completa `type: "strength"` × `level` (beginner/intermediate/advanced) × `equipment` (home/gym) = 6 combinaciones × ~6 ejercicios = ~36-40, cubriendo grupos musculares (legs/chest/back/shoulders/arms/core). `equipment` estrictamente `home`/`gym`/`nil` (nunca otro valor — `suitable?` no matchearía). Añadir algunos `cardio`/`mobility` para variedad del catálogo aunque `TrainingPlanBuilder` hoy solo seleccione `strength`.
- Rake task idempotente `db:seed:catalog` (o namespace similar) invocado desde `db/seeds.rb`, usando `find_or_initialize_by(name:)` como el admin actual.
- Todo con `status: "published"`, `ai_origin: nil`.
- Separación: los seeds de catálogo son datos base reutilizables (no solo dev) — corren siempre, no solo en `Rails.env.development?` (a diferencia del admin dev).

### Out of scope
- Import real contra la API de USDA (requeriría `USDA_API_KEY`, dependencia de red en CI) — se deja para un ticket aparte si se decide automatizar el import real.
- Generación de catálogo con IA (MVP 3).
- Imágenes de catálogo.

## Closed decisions
- Tags en **inglés**, alineados con `spec/factories/recipes.rb` y `esquema-bd.md` (no con el español de `enfoque-microbiota.md`) — consistente con la regla de CLAUDE.md de identificadores técnicos en inglés.
- Cobertura de ejercicios: **completa** (3 niveles × 2 equipos), no solo wildcards — para que "material limitado" (ticket AC) tenga variedad real, no solo comodines.
- Alimentos: **subconjunto curado a mano**, sin llamada HTTP externa — sin dependencia de red/credenciales en dev/CI. `source: "own"`.
- `RecipeFood.quantity_g` con valores realistas por ingrediente (no todos a 100g fijo como la factory).

## Expected behavior
- `bin/rails db:seed` (dos veces seguidas) no duplica ninguna fila (idempotente).
- Tras el seed: `Exercise.published.where(type: "strength").count >= 30`, `Recipe.published.count` con rango de kcal amplio, `Food.published.count` ~40-60.
- Un perfil con `equipment: "home"` y cualquier `level` obtiene 5 ejercicios de fuerza candidatos.
- `GenerateNutritionPlan`/`GenerateTrainingPlan` para un perfil de ejemplo devuelven planes completos (7 días, 4 slots/día nutrición; sesiones con bloque de fuerza).

## Expected output
`db/seeds.rb` invoca el rake task de catálogo; catálogo poblado y verificado con specs de generación end-to-end (request/service spec que corre el generador contra el seed real, no mocks).

## Success criteria
- `bin/rails db:seed` deja catálogo suficiente para generar ambos planes completos para un perfil de ejemplo.
- Ejecutarlo dos veces no duplica nada.
- Un perfil con material limitado (ej. solo peso corporal / home sin equipo) también obtiene plan con ejercicios reales (no vacío).

## Architectural impact
- Affected services: backend.
- Referenced decisions: none.
- Requires a new decision?: no.

## Verification without automated tests
### Manual flow
1. `bin/rails db:seed` dos veces → mismo count de filas.
2. `bin/rails runner` generando un training+nutrition plan para un perfil de ejemplo con `equipment: "home"` → planes no vacíos.
### What to check
- Ningún ejercicio published con `equipment` fuera de `home`/`gym`/nil.
- Ninguna receta published con `kcal` nil.
- `RecipeFood` referencia siempre foods existentes (FK).

## Risks
- Datos nutricionales inventados/imprecisos → se marcan `source: "own"` (no `usda`) para no aparentar precisión que no tienen; son para demo/dev, no producción real de alimentos.
- Volumen insuficiente de ejercicios en algún `(level, equipment)` → mitigado por la cobertura completa cerrada arriba (6 combinaciones × ~6 cada una).
