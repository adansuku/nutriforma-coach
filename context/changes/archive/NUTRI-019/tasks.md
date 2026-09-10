# Plan + tasks: NUTRI-019

## Strategy
De abajo arriba: primero las 3 capas API nuevas/ampliadas (`exercises.ts`,
`recipes.ts`, `substitutions.ts`), cada una con test siguiendo el patrón
`injuries.ts`/`measurements.ts`. Luego la constante de motivos por tipo
(patrón `INJURY_AREAS`). Después la UI: en vez de un modal (no hay
precedente en el repo, y el ticket no lo exige), cada fila de `plan.tsx`
expande inline una sección de sustitución al pulsar "Sustituir" — lista de
alternativas (chips u opciones simples) + motivo + confirmar, mismo espíritu
que las tarjetas ya usadas en `injuries.tsx`. Por último el test de
interacción en `plan.tsx`.

## Files to touch
- `mobile/src/app/(app)/plan.tsx`: añadir acción "Sustituir" a cada
  ejercicio y comida del día 1.

## New files
- `mobile/src/api/exercises.ts`: `listExercises({ muscle_group })` →
  `Exercise[]`.
- `mobile/src/api/exercises.test.ts`.
- `mobile/src/api/recipes.ts`: `listRecipes()` → `Recipe[]`.
- `mobile/src/api/recipes.test.ts`.
- `mobile/src/api/substitutions.ts`: `substituteExercise(id, { exercise_id,
  reason? })`, `substituteMeal(id, { recipe_id, reason? })`.
- `mobile/src/api/substitutions.test.ts`.
- `mobile/src/features/plan/substitution-reasons.ts`: constantes
  `EXERCISE_REASONS`, `MEAL_REASONS` (`Option[]`, patrón
  `profile-options.ts`).
- `mobile/src/features/plan/plan-screen.test.tsx`: test de la interacción de
  sustitución en `plan.tsx` (patrón `injuries-screen.test.tsx`).

## Safety net
- Reversibility: acción aditiva sobre una pantalla existente — revertible
  con el commit; no toca backend ni otras pantallas.
- What can break: el resto de `plan.tsx` (estado vacío, generación de plan)
  si la sección de sustitución se integra mal en el árbol de componentes —
  mitigar manteniendo la sustitución como bloque condicional aislado por
  fila, sin tocar la lógica de carga/generación existente.
- Rollback plan: revertir el commit; no hay migración de datos ni cambio de
  contrato de API (el backend no se toca).

## Characterization tests (or verification)
`plan.tsx` ya tiene comportamiento de producto (carga, estado vacío,
generación) que no se debe romper. Antes de tocarlo: correr `npm test` para
confirmar que no hay tests previos de `plan.tsx` que caractericen su
comportamiento actual (verificar); si no los hay, el `plan-screen.test.tsx`
nuevo de la task final cubre tanto lo existente como lo añadido.

## Tasks (15–60 min)
- [x] 1. `mobile/src/api/exercises.ts`: `listExercises(params?: {
      muscle_group?: string })` → GET `/exercises` con query string opcional
      (patrón `getProgress` de `measurements.ts` para construir query
      string). Tipo `Exercise = { id, name, type, muscle_group, equipment,
      sport, level, video_url, image_url }` (todos nullable salvo `id`,
      `name` — derivar de `ExerciseSerializer::FIELDS`).
- [x] 2. `mobile/src/api/exercises.test.ts`: test de `listExercises` sin
      params y con `muscle_group` (verificar query string) — patrón
      `measurements.test.ts`.
      → 2/2 pasan.
- [x] 3. `mobile/src/api/recipes.ts`: `listRecipes()` → GET `/recipes` sin
      params. Tipo `Recipe = { id, name, kcal, protein, carbs, fat, tags }`
      (derivar de `RecipeSerializer::LIST_FIELDS`).
- [x] 4. `mobile/src/api/recipes.test.ts`: test de `listRecipes` — patrón
      `measurements.test.ts`.
      → 1/1 pasa.
- [x] 5. `mobile/src/api/substitutions.ts`: `substituteExercise(id, {
      exercise_id, reason? })` → POST `/session-exercises/:id/substitute`
      body `{ exercise_id, reason }` (sin wrapper de recurso, a diferencia
      de `injuries`/`measurements` — verificado contra
      `session_exercises_controller.rb`: usa `params.require(:exercise_id)`
      directo, no `params.require(:substitution)`); `substituteMeal(id, {
      recipe_id, reason? })` → POST `/meals/:id/substitute` body `{
      recipe_id, reason }`, mismo patrón sin wrapper.
- [x] 6. `mobile/src/api/substitutions.test.ts`: tests de ambas funciones —
      verificar URL, método POST, body sin wrapper — patrón
      `measurements.test.ts`.
      → 2/2 pasan.
- [x] 7. `mobile/src/features/plan/substitution-reasons.ts`: `EXERCISE_REASONS:
      Option[]` (`disliked`→"No me gusta", `no_equipment`→"No tengo
      material", `injury`→"Molestia o lesión", `no_time`→"Falta de tiempo",
      `other`→"Otro"), `MEAL_REASONS: Option[]` (`disliked`→"No me gusta",
      `missing_ingredients`→"Sin ingredientes", `no_time`→"Falta de tiempo",
      `other`→"Otro") — reutiliza el tipo `Option` de `profile-options.ts`.
- [x] 8. `mobile/src/app/(app)/plan.tsx`: añadir acción de sustitución —
      - Cada fila de ejercicio y cada fila de comida gana un botón/enlace
        "Sustituir" que expande inline: carga de alternativas (`useState`
        + fetch al expandir, no precargar todo de inicio), lista de
        alternativas seleccionables (nombre + info básica), selector de
        motivo (`OptionGroup` con `EXERCISE_REASONS`/`MEAL_REASONS`), botón
        confirmar deshabilitado sin alternativa elegida.
      - Alternativas de ejercicio: `listExercises({ muscle_group:
        e.exercise.muscle_group })`, excluyendo el propio ejercicio actual
        de la lista si aparece.
      - Alternativas de comida: `listRecipes()` sin filtro, excluyendo la
        receta actual de la lista.
      - Catálogo de alternativas vacío tras excluir el actual → mensaje "No
        hay alternativas disponibles", sin botón confirmar.
      - Confirmar → `substituteExercise`/`substituteMeal`; éxito → refetch
        completo (`plansApi.latestTrainingPlan()` +
        `plansApi.latestNutritionPlan()`, patrón ya usado en `load()`),
        colapsar la sección expandida; error → mensaje genérico en español,
        sección se mantiene expandida (no se pierde la selección).
      - Guard de fila: mientras una sustitución de esa fila está en curso,
        deshabilitar solo esa fila (no toda la pantalla — cada
        ejercicio/comida es independiente).
      — mobile/src/app/(app)/plan.tsx
- [x] 9. Verificar manualmente typecheck/lint tras la pantalla completa:
      `npm run typecheck` + `npm run lint`.
      → ambos limpios.
- [x] 10. `mobile/src/features/plan/plan-screen.test.tsx`: test de la
      interacción de sustitución con `@testing-library/react-native` —
      mockear `api/plans`, `api/exercises`, `api/recipes`,
      `api/substitutions`; casos: (a) expandir "Sustituir" en un ejercicio
      → se listan alternativas del mismo `muscle_group`, (b) elegir
      alternativa + motivo + confirmar → llama a `substituteExercise` con
      el `exercise_id` correcto y refetch del plan, (c) mismo flujo para
      comida con `substituteMeal`, (d) catálogo de alternativas vacío →
      mensaje, sin botón confirmar, (e) error genérico al sustituir.
      → 5/5 pasan. "Sustituir" aparece una vez por fila (ejercicio y
      comida) — tests usan `getAllByText('Sustituir')[0|1]` para
      distinguir cuál fila se expande.
- [x] 11. Verificación completa: `npm test` (suite completa) + `npm run
      typecheck` + `npm run lint` — confirmar verde; `npx expo export
      --platform web` para confirmar que el bundle compila.
      → 72/72 tests, typecheck y lint limpios, bundle web compila.
