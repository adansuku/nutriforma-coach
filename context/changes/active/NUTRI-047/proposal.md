# NUTRI-047: Bloques reutilizables de dieta (comida, día, semana)

## Story
As a coach (owner/coach/assistant of an organization), I want to save meals, nutrition days and nutrition weeks as reusable blocks with kcal and macro totals computed by the backend, so that I reuse a "día tipo" or "semana tipo" and scale it to another client's kcal target in one gesture.

## Goal
Enable the nutrition kinds already reserved in `blocks` (`meal`, `nutrition_day`, `nutrition_week`) with a new `block_recipes` table, backend-computed totals (per recipe row, per meal, per day, per week), derived diet tags and allergens, and API actions to scale servings to a kcal target and to save a client's plan day as a block. Same endpoints and permission cells as NUTRI-046.

## Scope
### In scope
- Migration (additive): `block_recipes` (uuid; `block_id` FK cascade; `recipe_id` FK **restrict**; `position` int NOT NULL; `servings` float NOT NULL default 1.0; `meal_type` string null; `time` string null "HH:MM"; `notes` text; timestamps; index block_id+position, index recipe_id). No change to existing tables.
- Leaf nutrition kinds `meal` and `nutrition_day` have `block_recipes`, no slots, no exercises. `nutrition_week` is composite: slots with `nutrition_day` children only, `day_offset` 0..6, **at most one day per `day_offset`** (422 `day_taken`).
- `BlockRecipe` validations: block is `meal` or `nutrition_day` (else `not_nutrition`); `servings` > 0 and ≤ 50; `meal_type` ∈ `Meal::TYPES`, **required for `nutrition_day` rows**, optional for `meal`; `time` matches `Meal::TIME_FORMAT`; `notes` ≤ 1000. Recipes must be in `Recipe.library_for(org)` (published global or own) → else 422 `recipes.outside_library`.
- `session_type` only for training kinds (nutrition block with `session_type` → 422). `sport` stays optional on any kind.
- Stable order: request array order → `position` 0..n-1; reads ordered by `position, id`. Meals in a day = rows grouped by `meal_type` in order of first appearance.
- Pure PORO `Nutrition::BlockTotals` (`app/domain/nutrition/`): from rows `{servings, recipe macros per serving}` → per-row totals, per-meal totals, block totals; week = sum of its days + `daily_average` over the days present. Unrounded sums, rounded at the edge (kcal integer, macros 1 decimal). A recipe without `kcal` counts as 0 and marks `complete: false`.
- Pure PORO `Nutrition::ScaleServings`: factor = target_kcal / current kcal; each row's servings × factor rounded to 0.01 (min 0.01). Current kcal 0 → error `no_kcal`.
- Derived `diet_tags` (each of `Profile::DIET_PREFS` that **every** recipe satisfies, using `Rules::RecipeFilter::SATISFIED_BY`; empty block → []) and `allergens` (union of the recipes' allergens via `Recipe.with_allergens`). Week = diet tags satisfied by every recipe of all its days (an empty day doesn't wipe them) / union of allergens. Exposed so NUTRI-048 can warn with `Rules::RecipeFilter` when applying to an incompatible client.
- Query `Blocks::NutritionQuery.call(blocks)` loads in batched queries (no N+1) the rows + recipes (with allergens) for leaf blocks and for week children → `{ block_id => summary }` used by index, detail and composite slots.
- API (same base `/v1/organizations/:organization_id/blocks`):
  - `POST`/`PATCH` accept the three nutrition kinds and a `recipes` array (`recipe_id, servings, meal_type, time, notes`); `exercises` on a nutrition block / `recipes` on a training block → 422.
  - Index summary and child summaries gain `nutrition` (`null` for training kinds): `{ totals: {kcal, protein, carbs, fat, fiber_g}, daily_average (week only, else null), days_count (week only), complete, diet_tags, allergens }`. New filter `recipe_id`.
  - Detail of `meal`/`nutrition_day` adds `recipes` (row + recipe summary + row totals) and `meals` (`[{ meal_type, time, recipe_row_ids, totals }]`); `nutrition_week` detail = slots with child summary (with its nutrition).
  - `POST :id/scale` `{ target_kcal (100..10000 integer), in_place (bool, default false), version }`: only `meal`/`nutrition_day` (week → 422 `not_supported`, its days are shared). Default creates a **draft copy** (`copied_from_id`, name i18n "%{name} · %{kcal} kcal") with scaled servings → 201; `in_place: true` updates servings, bumps `version` (409 on stale) → 200. Permissions: copy = create (`edit_library`), in place = update.
  - `POST from_plan_day` `{ nutrition_plan_id, day (1..7), name, description, tags, status, sport }`: the plan's owner must be a client of the org in the user's `view_clients` reach (status ≠ invited) → else 404; builds a `nutrition_day` with one row per meal of that day (recipe, servings ‖ 1, `meal_type` = meal type, `time` = client's `resolved_meal_times[type]`), `source: plan`. Day without meals → 422 `empty_plan_day`.
  - `GET :id/schedule` stays training-only: nutrition kinds → 422 `not_supported`. `length_days` in detail: meal/day 1, nutrition_week 7.
  - Duplicate copies `block_recipes`. Delete of a day used in a week → 422 `in_use` (existing path).
- `Recipe has_many :block_recipes, dependent: :restrict_with_error` → `Library::DestroyItem` 422 when a block uses it (regression spec).
- i18n es + en (attribute errors, new errors, scaled name), API contract §12, DB schema (BLOCK_RECIPE), vision note, `context/services/backend.md`.

### Out of scope
- Editor UI (NUTRI-052), applying blocks to a client's plan and the incompatibility warning itself (NUTRI-048), meal blocks composed into days, scaling a week, per-macro targets, pagination.

## Closed decisions
- `nutrition_day` is a **leaf** with `block_recipes` (meal_type per row), not a composite of `meal` blocks: saving a client's day doesn't create N meal blocks, totals per meal come from grouping. A `meal` block is a reusable single meal; inserting it into a day is copying its rows (editor, NUTRI-052). *(default)*
- Totals are computed on read, never cached: private recipe macros can change after the block is saved. *(default)*
- Scaling defaults to a draft copy (non-destructive); `in_place` is opt-in. Servings rounded to 0.01 → totals within ±2 % of the target. *(default)*
- `daily_average` of a week divides by the days it has, not by 7. *(default)*
- From a plan day, `time` = the client's resolved meal time; servings nil → 1. *(default)*

## Expected behavior
- Normal: a `nutrition_day` of 2 400 kcal (4 meals) scaled to 2 000 kcal → copy whose `nutrition.totals.kcal` is within 2 000 ± 2 %; macros scale with it; the original is untouched.
- Edge: day row without `meal_type` → 422; week with two days on offset 3 → 422 `day_taken`; week child = meal → 422 `wrong_kind`; scale an empty day → 422 `no_kcal`; `recipes` with a draft global recipe → 422; vegan + vegetarian recipes → `diet_tags` = [vegetarian]; recipe with nuts → `allergens` includes nuts.
- Failure: non-member → 404; plan day of a client out of reach → 404; assistant scaling in place a published block → 403; delete a recipe used in a block → 422.

## Success criteria
- Request spec for the acceptance criterion (2 400 → 2 000 kcal, ±2 %); PORO, model, service, query and request specs green; RuboCop, Brakeman green.

## Architectural impact
- Affected services: backend. Referenced: `blocks-single-table-with-slots.md`, `library-on-catalog-tables.md`, `permission-matrix-single-poro.md`, `pundit-scope-first-then-authorize.md`, `diet-allergies-closed-values.md`. New decision: yes — "nutrition blocks: leaf days with block_recipes, totals on read".

## Risks
- N+1 when listing many nutrition blocks: batched `Blocks::NutritionQuery`, covered by a query-count spec.
- Recipe deletion blocked by blocks: FK restrict + existing 422 path.
- Rounding drift on scaling: 0.01 steps; spec asserts ±2 %.
