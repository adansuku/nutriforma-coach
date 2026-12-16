# NUTRI-022: Respetar dieta y alergias en el generador de nutrición

## Story
Como usuario con alergias o una dieta declarada, quiero que mi plan de
comidas y sus alternativas nunca incluyan algo prohibido, para que la app
sea segura de usar y creíble desde el primer check-in.

## Goal
`GenerateNutritionPlan` (y `GET /recipes`/`GET /exercises` para las
alternativas de "Cambiar") filtran el catálogo por la dieta y las alergias
del perfil autenticado. Las alergias son una restricción dura (nunca se
sirve); la dieta filtra el catálogo elegible. Si un hueco de comida no
tiene ninguna receta elegible, el plan se genera igualmente con los huecos
que sí se cubren, y la respuesta avisa de los huecos sin cubrir.

## Context
Verificado en el código: `Rules::NutritionPlanBuilder#closest_recipe`
minimiza solo distancia de kcal — su propio comentario dice "respecting the
athlete's dietary tags" pero no lo hace. `ApplySubstitution` sobrescribe sin
ninguna validación. `profiles.diet_prefs`/`allergies` son hoy `string`
simples tratados como texto libre en mobile (sin selector cerrado) — no se
pueden matchear de forma fiable contra catálogo controlado, el mismo
problema que resolvió `injury-area-closed-selector.md` para lesiones.
`recipes` no tiene columna `allergens` propia (el ticket la menciona pero no
existe): vive en `foods.allergens`, y las recetas se componen de `foods` vía
`recipe_foods`. El seed real (`catalog.rake`) ya puebla `recipes.tags` con
dieta (`vegetarian`, `vegan`, `gluten_free`, `lactose_free`) pero nunca
puebla `foods.allergens` en ningún alimento.

## Scope
### In scope
- Migración: `profiles.diet_prefs` pasa de `string` a `string[]` (un
  usuario puede ser vegano **y** sin gluten a la vez); `profiles.allergies`
  ya es compatible como lista de texto, se normaliza también a `string[]`
  para consistencia con `foods.allergens`/`recipes.tags`. Validación de
  valores cerrados en el modelo (`inclusion` sobre cada elemento).
- Valores cerrados: dieta = `vegetarian`/`vegan`/`gluten_free`/`lactose_free`
  (mismos que ya usa `recipes.tags`); alergias =
  `huevo`/`lactosa`/`frutos_secos`/`marisco`/`gluten` (derivados de los
  alimentos reales del seed: huevo, lácteos, frutos secos, gambas,
  cereales con gluten).
- Poblar `foods.allergens` en `lib/tasks/catalog.rake` para los alimentos
  del seed que correspondan (huevo→huevo, lácteos→lactosa, almendras/
  nueces→frutos_secos, gambas→marisco, pan/pasta/avena→gluten). Cambio
  aditivo sobre el mismo `find_or_initialize_by`, no se tocan nombres ni
  macros existentes.
- `Rules::RecipeFilter` (PORO nuevo): dado un recipe candidate con `tags` y
  sus `allergens` agregados (de los `foods` que lo componen), decide si es
  elegible para un `diet_prefs`/`allergies` dados. Alergia presente en
  cualquier food del recipe → excluido sin excepción. Dieta: el recipe debe
  tener **todos** los tags de dieta declarados por el usuario (vegano
  implica también cumplir vegetarian si las tags de seed no son
  jerárquicas — verificar en la tarea de build).
- `GenerateNutritionPlan`/`Rules::NutritionPlanBuilder` filtran
  `recipe_candidates` por `Rules::RecipeFilter` antes de elegir por kcal. Si
  un slot de comida de un día no tiene ningún candidato elegible, se omite
  ese `PlannedMeal` (no se inventa ni se sirve nada prohibido) y se registra
  en una lista de huecos sin cubrir que el servicio adjunta al resultado.
- `GET /v1/recipes`: cuando el usuario autenticado tiene perfil con
  `diet_prefs`/`allergies`, el listado los aplica por defecto (mismo
  filtro que el generador) — así las alternativas de "Cambiar" una comida
  ya no muestran recetas prohibidas. Sin perfil o sin restricciones
  declaradas, comportamiento actual sin cambios. **`GET /v1/exercises` no
  se toca**: dieta y alergias son conceptos alimentarios, no aplican a
  ejercicios — corrección sobre la redacción original del ticket, que
  agrupaba ambos bajo "las alternativas de Cambiar".
- `ApplySubstitution` valida como red de seguridad: si el `new_id` elegido
  viola dieta/alergias del perfil, rechaza con un error explícito (no
  silencioso) en vez de aplicar la sustitución.
- Specs exhaustivas: cada alérgeno excluye correctamente: usuario
  vegetariano no recibe carne/pescado; combinación vegano+sin_gluten;
  hueco sin cobertura se reporta, no se rellena con algo prohibido;
  `ApplySubstitution` rechaza una sustitución prohibida.

### Out of scope
- UI de mobile: el selector cerrado de chips para `diet_prefs`/`allergies`
  en el onboarding/perfil (hoy input de texto libre) — ticket aparte,
  mismo patrón que `injury-area-closed-selector.md`. Este ticket solo deja
  el contrato de API listo (acepta/devuelve arrays con los valores
  cerrados) para que ese ticket futuro lo consuma.
- Aversiones en texto libre (NUTRI-041).
- Filtrar `Food` directamente en ningún endpoint público (no tiene CRUD
  público; solo se consume agregado vía `Recipe`).

## Closed decisions
- **Alcance**: solo backend. Mobile sigue enviando texto libre por ahora;
  el backend valida contra los valores cerrados y rechaza (422) cualquier
  valor fuera de la lista — esto fuerza a mobile a adaptarse cuando se haga
  su propio ticket, sin dejar una ventana silenciosa de datos inválidos.
- **Tipo de columna**: `diet_prefs` migra a `string[]` (antes `string`
  único). Migración con `change_column` + conversión del dato existente (si
  alguna fila tiene un valor no vacío, se envuelve en un array de un
  elemento; vacío/nil se mantiene).
- **Huecos sin cobertura**: plan parcial + array `unfilled_meals: [{day,
  type}]` en la respuesta de `POST /nutrition-plans/generate` y en la
  respuesta implícita de `POST /checkins` (vía el job de NUTRI-021) — no se
  bloquea toda la generación con un 422.
- **Alternativas de "Cambiar" (solo comidas)**: doble capa — `GET /recipes`
  filtra por defecto para el usuario autenticado con perfil (evita mostrar
  lo prohibido), y `ApplySubstitution` valida igual como red de seguridad
  cuando `kind: "meal"` (evita que un cliente que ignore el filtro fuerce
  algo prohibido vía el `new_id` directo). La rama `kind: "exercise"` de
  `ApplySubstitution` no cambia — dieta/alergias no aplican a ejercicios.
- **Jerarquía de dieta**: a confirmar en el build leyendo los `tags` reales
  del seed — si `vegan` no incluye automáticamente `vegetarian` en los
  datos, `Rules::RecipeFilter` debe tratar "vegano" como subconjunto
  explícito (toda receta vegana ya es vegetariana por definición
  nutricional, aunque el tag no se repita).

## Expected behavior
- Normal: usuario vegetariano con alergia a frutos secos recibe un plan
  donde cada `Meal` tiene un `recipe_id` sin carne/pescado ni ingredientes
  con `allergens` incluyendo `frutos_secos`.
- Edge: combinación vegano + sin gluten + sin lactosa deja pocas recetas
  elegibles en algún slot → ese slot se omite y aparece en
  `unfilled_meals`, el resto del plan se genera con normalidad.
- Failure: `ApplySubstitution` con un `new_id` que tiene un alérgeno
  declarado → la transacción no se ejecuta, se devuelve un error claro
  (`422` con mensaje i18n) y no se crea ningún `Substitution`.

## Expected output
Migración `backend/db/migrate/..._change_diet_prefs_to_array_on_profiles.rb`,
cambios en `backend/app/models/profile.rb`, `backend/app/domain/rules/recipe_filter.rb`
(nuevo), `backend/app/domain/rules/nutrition_plan_builder.rb`,
`backend/app/services/generate_nutrition_plan.rb`,
`backend/app/services/apply_substitution.rb` (solo la rama `kind: "meal"` —
`"exercise"` no aplica, ver Closed decisions),
`backend/app/controllers/v1/recipes_controller.rb`,
`backend/lib/tasks/catalog.rake` (allergens poblados),
`backend/config/locales/es.yml` (mensaje de rechazo),
`docs/02-datos/esquema-bd.md`, `docs/03-api/contrato-api.md`,
`docs/05-reglas/motor-reglas.md`.

## Success criteria
- Ningún plan ni alternativa contiene un alérgeno declarado por el usuario
  (criterio de aceptación literal del ticket, verificado end-to-end contra
  el seed real con `allergens` poblado).
- Un usuario vegetariano no recibe carne ni pescado (criterio literal,
  verificado contra el seed real).
- Un hueco sin cobertura se reporta explícitamente, nunca se rellena con
  algo prohibido.
- `ApplySubstitution` rechaza una sustitución prohibida con un error claro.
- `bundle exec rspec`, RuboCop, Brakeman en verde.

## Architectural impact
- Affected services: backend
- Referenced decisions: `injury-area-closed-selector.md` (mismo patrón de
  texto libre vs. valores controlados, precedente directo)
- Requires a new decision?: yes — el patrón de "valores cerrados en backend
  mientras mobile sigue con texto libre" y la columna `allergens` poblada
  en el seed no tienen decisión previa documentada.

## Verification without automated tests
### Manual flow
1. `bin/dev` levantado, `bin/rails db:seed` para poblar `allergens` nuevos.
2. Crear un perfil con `allergies: ["frutos_secos"]` vía `PATCH /v1/profiles`.
3. `POST /v1/nutrition-plans/generate`: revisar que ninguna receta del plan
   tiene un food con `allergens` incluyendo `frutos_secos`.
4. `GET /v1/recipes` con ese mismo usuario autenticado: confirmar que no
   aparece ninguna receta con frutos secos en el listado.
5. Intentar `POST /v1/meals/:id/substitute` con el `recipe_id` de una receta
   con frutos secos: confirmar `422`.

### What to check
- Logs: sin N+1 al agregar `allergens` de los foods de cada receta
  candidata (usar `includes`/`preload` en la query de candidatos).
- DB: `foods.allergens` poblado tras `db:seed` para los alimentos
  relevantes; `profiles.diet_prefs` acepta array tras la migración.
- API/UI: `GET /recipes` devuelve menos resultados para un usuario con
  restricciones que para uno sin perfil.

## Risks
- Migrar `diet_prefs` de `string` a `string[]` en una columna con datos
  reales (demo/dev) requiere conversión explícita, no solo
  `change_column_default` — se revisa en el build si hay filas con datos
  que convertir o si está vacía en todos los entornos actuales (probable,
  dado que nunca se consumió).
- Filtrar el catálogo puede dejar slots sin cobertura con combinaciones
  estrictas — aceptado y gestionado vía `unfilled_meals`, no es un bug.
- `GET /recipes`/`GET /exercises` cambian su comportamiento por defecto
  para cualquier usuario con perfil y restricciones ya declaradas (aunque
  sea texto libre hoy) — se mitiga normalizando/validando esos valores al
  migrar: una fila con texto libre no reconocido no debe crashear el
  filtro, se trata como "sin restricción válida" (fail-open, mismo patrón
  que `Rules::InjuryZoneMap`) hasta que mobile pase a selector cerrado.
