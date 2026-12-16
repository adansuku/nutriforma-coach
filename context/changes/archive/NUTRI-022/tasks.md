# Plan + tasks: NUTRI-022

## Strategy
Primero el dato (migración + seed de `allergens`), después el PORO puro de
filtrado (`Rules::RecipeFilter`, sin DB, fácil de testear aislado), luego
los consumidores en orden de impacto (generador → catálogo de alternativas
→ sustitución), y al final la verificación end-to-end contra el seed real.

## Files to touch
- `backend/app/models/profile.rb` — `diet_prefs` validado como array de
  valores cerrados; `allergies` idem.
- `backend/app/domain/rules/nutrition_plan_builder.rb` — `closest_recipe`
  solo elige entre candidatos ya filtrados (recibidos del service, no
  filtra él mismo — mantiene el PORO ciego a cómo se decidió la elegibilidad).
- `backend/app/services/generate_nutrition_plan.rb` — `recipe_candidates`
  filtra por `Rules::RecipeFilter` antes de pasar al builder; recoge
  `unfilled_meals` cuando un slot no tiene candidato.
- `backend/app/services/apply_substitution.rb` — valida con
  `Rules::RecipeFilter` antes de `overwrite!` cuando `kind == "meal"`.
- `backend/app/controllers/v1/recipes_controller.rb` — aplica el filtro del
  perfil autenticado por defecto.
- `backend/app/controllers/v1/nutrition_plans_controller.rb` — expone
  `unfilled_meals` en la respuesta de `generate`.
- `backend/lib/tasks/catalog.rake` — puebla `allergens` en los foods del
  seed.
- `backend/config/locales/es.yml` — mensaje de rechazo de
  `ApplySubstitution`.
- `docs/02-datos/esquema-bd.md`, `docs/03-api/contrato-api.md`,
  `docs/05-reglas/motor-reglas.md` — documentan el nuevo filtro y el
  cambio de tipo de `diet_prefs`.

## New files
- `backend/db/migrate/20261026084230_change_diet_prefs_to_array_on_profiles.rb`
- `backend/app/domain/rules/recipe_filter.rb`
- `backend/spec/domain/rules/recipe_filter_spec.rb`
- `backend/spec/services/generate_nutrition_plan_diet_spec.rb`
- `backend/spec/services/apply_substitution_diet_spec.rb`
- `backend/spec/requests/v1/recipes_diet_spec.rb`

## Safety net
- Reversibility: rama única `feature/NUTRI-022-*`; revert = `git revert` del PR.
- What can break: cualquier spec existente que asuma que
  `GenerateNutritionPlan`/`NutritionPlanBuilder` no filtran nada
  (`generate_nutrition_plan_seed_spec.rb`, `generate_nutrition_plan_adjustment_spec.rb`)
  — deben seguir en verde para un perfil sin `diet_prefs`/`allergies`
  (comportamiento por defecto sin cambios). Cualquier spec de
  `ApplySubstitution`/`RecipesController` por el mismo motivo.
- Rollback plan: los specs existentes de generación y sustitución corren
  tras cada tarea que los toca; si algo se rompe, se arregla antes de
  seguir.

## Characterization tests (or verification)
Antes de modificar código existente:
- [x] Baseline: `bundle exec rspec spec/services/generate_nutrition_plan_seed_spec.rb spec/services/generate_nutrition_plan_adjustment_spec.rb spec/requests/v1/recipes_spec.rb` → 11/11 verde.
- [x] `Profile.where.not(diet_prefs: [nil, ""]).count` y lo mismo para
      `allergies` → 0 en ambos en `development`. Sin datos reales que
      convertir: la migración puede cambiar el tipo sin lógica de
      conversión.
- [x] Jerarquía vegan/vegetarian resuelta con datos reales: "Kombucha con
      fresas" tiene `%w[vegan gluten_free lactose_free fermented]` **sin**
      `vegetarian` explícito — el seed no repite el tag siempre. Decisión:
      `Rules::RecipeFilter` trata "vegano" como que implica "vegetariano"
      automáticamente (regla de dominio, no depende de que el seed repita
      el tag).

## Tasks (15–60 min)
- [x] 1. Migración `change_diet_prefs_to_array_on_profiles`: tanto
      `diet_prefs` como `allergies` pasan de `string` a `string[] not null
      default []` (ambas, por consistencia con
      `foods.allergens`/`recipes.tags` — sin datos reales que convertir,
      confirmado en la characterization test). `using:
      "coalesce(string_to_array(col, ','), ARRAY[]::varchar[])"` para que
      las filas `NULL` existentes pasen a `[]`, no a `NULL` (el primer
      intento sin `coalesce` falló con `NotNullViolation` — hay filas NULL
      aunque ninguna tenga contenido no vacío). Aplicada en `development` y
      `test`. `ProfilesController#profile_params` actualizado a
      `permit(diet_prefs: [], allergies: [])` (antes escalares) —
      `db/migrate/20261026084230_change_diet_prefs_to_array_on_profiles.rb`,
      `app/controllers/v1/profiles_controller.rb`
- [x] 2. `Profile`: constantes `DIET_PREFS`/`ALLERGIES` + `validate`
      custom (patrón de `Goal#target_date_must_be_future`) que rechaza
      cualquier elemento fuera de la lista cerrada al **guardar** (422
      claro para mobile). El fail-open del riesgo documentado en la spec
      aplica solo al **filtro de lectura** (`Rules::RecipeFilter`, tarea
      4) sobre datos ya persistidos que pudieran quedar obsoletos si la
      lista cambia — son reglas distintas y compatibles. Traducción
      `errors.messages.inclusion` ya existe en español vía `rails-i18n`,
      sin clave nueva. 6 tests, verde — `app/models/profile.rb`,
      `spec/models/profile_spec.rb` (nuevo)
- [x] 3. `ALLERGENS_BY_FOOD` (hash separado, no otra columna de la tupla
      — la mayoría de filas no tienen alérgeno) poblado para 18 foods del
      seed (huevo×2, lácteos×5, frutos secos×2, pescado/marisco×4,
      gluten×5) — cambio aditivo sobre el `assign_attributes` existente,
      nombres/macros sin tocar. **Nota**: pescado (salmón, atún, merluza)
      se agrupa bajo el único valor `marisco` de `Profile::ALLERGIES` —
      clínicamente son alergias distintas (pescado vs. crustáceos/moluscos)
      pero la lista cerrada del ticket no las separa; aceptado como
      simplificación del MVP, a revisar si el socio experto lo pide.
      Verificado con `bin/rails db:seed` + conteo (18 foods con
      `allergens` no vacío) y baseline de generadores sigue verde —
      `lib/tasks/catalog.rake`
- [x] 4. `Rules::RecipeFilter` (PORO puro, sin DB):
      `new(diet_prefs:, allergies:).eligible?(recipe)` — excluye si
      cualquier `allergen` del recipe (agregado de sus foods, calculado
      por el caller) está en `allergies`; exige que el recipe satisfaga
      cada `diet_prefs` declarado. Jerarquía resuelta vía `SATISFIED_BY`
      (mapa dieta→tags que la cumplen, no al revés): "vegetarian" se
      satisface con el tag `vegetarian` **o** `vegan` — así "Kombucha con
      fresas" (`vegan` sin `vegetarian` explícito en el seed real) cuenta
      correctamente como vegetariana. 8 tests (incluye ese caso real),
      verde — `app/domain/rules/recipe_filter.rb`,
      `spec/domain/rules/recipe_filter_spec.rb` (nuevo)
- [x] 5. `GenerateNutritionPlan#recipe_candidates`: cada candidato trae
      `allergens` como un `SELECT` con subquery agregada
      (`array(SELECT DISTINCT unnest(...))`, un solo round-trip, sin N+1);
      filtra por `Rules::RecipeFilter` antes de pasarlos al builder.
      **Contrato preservado**: `#call` sigue devolviendo el `plan`
      directamente (no un wrapper) — hay 5 callers existentes
      (`regenerate_weekly_plans_job.rb`, el controller de NUTRI-021, y 3
      specs) que esperan eso; en vez de romperlo, `unfilled_meals` queda
      como `attr_reader` legible tras `#call`.
      `Rules::NutritionPlanBuilder`: nuevo `UnfilledMeal` (Data.define) +
      `NutritionPlanDraft#unfilled_meals` — un slot sin candidato elegible
      se registra, nunca se rellena con lo que hubiera dado `min_by` sobre
      una lista vacía (que ya devolvía `nil` antes, solo que se descartaba
      sin registrar nada). 5 tests nuevos end-to-end contra el seed real
      (alergia excluye, vegetariano sin carne/pescado, combinación
      vegan+gluten_free+lactose_free coherente, exclusión total → huecos
      sin crash, sin restricciones → comportamiento sin cambios) + 91/91
      en toda la suite de `services`+`domain` — `generate_nutrition_plan.rb`,
      `app/domain/rules/nutrition_plan_builder.rb`,
      `generate_nutrition_plan_diet_spec.rb` (nuevo)
- [x] 6. `NutritionPlansController#generate`: `unfilled_meals` como
      `[{day, type}]` mergeado en el JSON de `NutritionPlanSerializer.detail`
      + 2 request specs nuevos (array vacío sin restricciones, huecos
      reportados con exclusión total forzada) — `nutrition_plans_controller.rb`,
      `spec/requests/v1/plans_spec.rb`
- [x] 7. `Recipe.with_allergens` (scope compartido, extraído de la tarea 5
      para no duplicar el SQL agregado en dos sitios — `GenerateNutritionPlan`
      ahora también lo usa). `RecipesController#index`: cuando
      `current_user.profile` tiene `diet_prefs`/`allergies` no vacíos,
      filtra el resultado de `RecipesQuery` con `Rules::RecipeFilter` antes
      de serializar; sin perfil o sin restricciones, comportamiento sin
      cambios. 4 request specs nuevos + 5 existentes siguen verdes —
      `app/models/recipe.rb`, `app/services/generate_nutrition_plan.rb`
      (refactor al scope compartido), `recipes_controller.rb`,
      `recipes_diet_spec.rb` (nuevo)
- [x] 8. `ApplySubstitution#reject_forbidden_meal!` (rama `kind: "meal"`
      únicamente; `exercise` no cambia): antes de `overwrite!`, valida el
      `new_id` con `Rules::RecipeFilter` contra el perfil de `@user`; sin
      perfil, no hace nada (mismo fail-open que el resto). Si no es
      elegible: `@record.errors.add(:recipe_id,
      :forbidden_by_diet_or_allergy)` + `raise
      ActiveRecord::RecordInvalid` — reutiliza el `rescue_from` ya
      existente en `ApplicationController` (422 con el mensaje i18n), sin
      tocar el controller. 7 tests de servicio + 1 request spec end-to-end
      (422 real) — `apply_substitution.rb`, `config/locales/es.yml`
      (clave nueva bajo `activerecord.errors.models.meal`),
      `apply_substitution_diet_spec.rb` (nuevo), `substitutions_spec.rb`
- [x] 9. i18n: ya resuelta dentro de la tarea 8 (misma pieza de trabajo,
      no tenía sentido separarla) — `activerecord.errors.models.meal.attributes.recipe_id.forbidden_by_diet_or_allergy`
      en `es.yml`, validado con `YAML.load_file`.
- [x] 10. Ya cubierto por las tareas 5-8, repartido donde cada pieza lo
      necesitaba en vez de un batch separado al final:
      `generate_nutrition_plan_diet_spec.rb` (vegetariano sin carne/pescado,
      alergia a frutos secos excluye, combinación estricta coherente +
      caso de exclusión total vía stub), `recipes_diet_spec.rb`
      (catálogo de alternativas filtrado), `substitutions_spec.rb`
      (sustitución prohibida rechazada end-to-end). Con el seed actual
      vegano+sin_gluten+sin_lactosa **no** deja huecos reales (hay 2
      recetas que cumplen las tres a la vez) — verificado, no asumido;
      el caso de hueco genuino se cubre con la exclusión total simulada.
- [x] 11. `docs/02-datos/esquema-bd.md`: `diet_prefs`/`allergies` ahora
      `string[]` con sus valores cerrados. `docs/03-api/contrato-api.md`:
      `GET /recipes` filtrado por perfil, `unfilled_meals` en
      `POST /nutrition-plans/generate`, `422` documentado en
      `POST /meals/{id}/substitute` (el contrato ya decía "respeta
      alergias y preferencias" desde antes de este ticket — otro
      comentario aspiracional que ahora es real). `docs/05-reglas/motor-reglas.md`
      §2.5 nueva: filtro de dieta/alergias, valores cerrados, nota sobre
      pescado/marisco agrupados.
- [x] 12. Verificación final: `bundle exec rspec` completo → 338/338
      verde (92.1% de cobertura); RuboCop sobre todos los ficheros tocados
      (139 ficheros) → sin offenses; Brakeman → solo el warning EOL de
      Rails preexistente, sin hallazgos nuevos (el SQL raw de
      `Recipe.with_allergens` es estático, sin interpolación de input de
      usuario — Brakeman no lo marca).
- [x] 13. Review (factoría): `Rules::RecipeFilter` ignoraba mal los valores
      de dieta desconocidos (texto libre previo) — exigía un tag con ese
      nombre y excluía todo el catálogo; ahora fail-open como dice la spec.
      `Profile` valida los valores cerrados solo si el campo cambia (una
      fila con texto libre antiguo no bloquea actualizar el peso). Tipos de
      mobile (`Profile.diet_prefs/allergies: string[]`) y `edit-profile`
      ajustados para no meter un array en un campo de texto. Ticket nuevo
      NUTRI-067 (selector de chips en mobile) y decisión
      `context/decisions/diet-allergies-closed-values.md`.
