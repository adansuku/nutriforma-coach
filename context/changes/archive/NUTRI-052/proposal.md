# NUTRI-052: Editor de bloques de dieta en el panel web

## Story
As a coach (owner/coach/assistant of an organization), I want to browse my recipe library and build meals, typical days and weeks of diet in the web panel `/admin/panel`, with kcal and macro totals computed by the backend live and the deviation from a target, so that I plan a client's diet from reusable blocks instead of meal by meal.

## Goal
In the backoffice coach panel, the library gains a **Recetas** tab (filters, photos, own recipes built from foods) and «Bloques» gains the three nutrition kinds: a meal editor, a day editor by meal slot with servings, live totals, macro bar, deviation from a target and «escalar a objetivo», and a week editor composing typical days.

## Context
Owner decision 2026-12-17: coach screens live in `/admin` (ERB + Tailwind + Hotwire, NUTRI-073); the Expo app is athlete-only. Domain already exists: library recipes/foods (§11, NUTRI-045: `Library::SaveItem/DuplicateItem/DestroyItem/Favorites/ReplaceIngredients`, `Library::RecipesQuery`, `Library::FoodsQuery`), nutrition blocks (§12, NUTRI-047: `Blocks::SaveBlock` with `recipes:`/`slots:`, `Blocks::ScaleBlock`, `Blocks::NutritionQuery`, `Nutrition::BlockTotals`; decision `nutrition-blocks-leaf-days-totals-on-read`). NUTRI-051 built the training side of the same screens (`Backoffice::Panel::BlocksController`, `BlockEditorForm`, `BlockPickersController`, `block_editor` Stimulus): this ticket extends them, keeping their patterns (whole-block form, DOM as source of truth, 409/422 re-render, ⌘/Ctrl+S, unsaved guard).

## Scope
### In scope
- **Schema (additive):** nullable `blocks.target` jsonb — the nutrition target of a meal/day/week `{ kcal, protein, carbs, fat }` (each optional; kcal integer 100..10 000, grams 0..1 000). Only nutrition kinds (training → 422 `not_supported`). API §12: create/update accept `target` (object or null), summary and detail return it. `Blocks::ScaleBlock` sets the result's target kcal to `target_kcal` and scales any macro targets by the same ratio (dropped when there was no kcal target).
- **Franja filter:** `Recipe::MEAL_TAGS` = `Meal::TYPES` (`breakfast lunch dinner snack`) join the recipe tag vocabulary (labels in backoffice + panel). `Library::RecipesQuery` gains `meal_type` (also in the API §11): recipes tagged with it **or with no meal tag at all** (an untagged recipe fits any slot).
- **Draft totals:** `Blocks::DraftNutrition` (query object) computes, for unsaved rows of a meal/day (recipe ids + servings + meal_type + time) or slots of a week (day block ids + day_offset), exactly what `Blocks::NutritionQuery` returns for a saved block (same `Nutrition::BlockTotals` input mapping): totals, row totals, meals, complete, diet_tags, allergens; weeks: per-day totals, week totals, daily average. Recipes/days out of the organization's reach are ignored. Plus `deviation(target)` per key: `{ actual, target, diff, percent, level }`, level `ok` (|%| ≤ 5), `warn` (≤ 10), `off` (> 10) — provisional bands.
- **Recipe library** (`/admin/panel/library/recipes`, tab next to Ejercicios): server search (debounced, Turbo Frame, `/` focuses) + filters diet (`vegetarian vegan gluten_free lactose_free` → tags), exclude allergens (`Profile::ALLERGIES`), kcal min/max, protein min, franja (`meal_type`), origin, status, favourites. Rows with photo (image_url) or monogram fallback, kcal + P/C/G per serving, allergen chips, own/global + draft/published chips, favourite toggle. Create/edit own recipe: name, base servings, instructions, tags (diet + franja + microbiota chips), image URL (preview), status if allowed, **ingredients** rows (food picker over `Library::FoodsQuery`, quantity_g, note; add/remove/reorder); macros per serving computed on save (shown read-only). Global → read-only + «Duplicar para editar». Delete own (in use → alert). Food CRUD in the panel is out (API already supports it).
- **Blocks list**: two groups of tabs, Entreno (Sesiones/Semanas/Programas) and Dieta (Comidas/Días/Semanas); nutrition rows show kcal (daily average for weeks) and diet/allergen chips.
- **Meal editor** (`meal`): name, tags, description, status, optional franja for the whole meal, recipe rows (thumb, name, servings stepper 0.25, notes, per-row kcal), reorder (buttons + Alt+↑/↓), remove; recipe picker (filters q + franja, Enter adds first).
- **Day editor** (`nutrition_day`): 4 franja sections (breakfast, lunch, dinner, snack — `Meal::TYPES` order) each with a time input and recipe rows (servings, notes, per-row kcal), «Añadir receta» (picker pre-filtered by the franja) and «Añadir comida guardada» (copies a saved `meal` block's rows into that franja). Per-franja totals, day totals, macro bar (P/C/G share of kcal), target inputs and deviation chips.
- **Week editor** (`nutrition_week`): 7 day columns (L–D), pick a saved `nutrition_day` and tick several days at once (one day per weekday; ticking an occupied day replaces it), remove; per-day kcal, week daily average vs target.
- **Live totals**: `POST /admin/panel/blocks/nutrition_preview` receives the editor form and returns a Turbo Stream replacing the totals panel(s) (rows, franjas, day/week, deviation) — the editor posts it debounced (~300 ms) on every change; the server-rendered edit page uses the same partial and code path. No client-side macro math.
- **Scale** (`POST /admin/panel/blocks/:id/scale`, meal/day only): target kcal (default the block target) and mode copy (default) / in place, via `Blocks::ScaleBlock`; copy → editor of the copy; in place uses `version` (409 → banner). Disabled while the editor has unsaved changes.
- Pickers: `blocks/picker/recipes` (library recipes, q + meal_type, max 30), `blocks/picker/blocks` extended with `parent_kind=nutrition_day` (saved meals) and `nutrition_week` (saved days); `library/recipes/picker/foods` (foods, max 30).
- Permissions as NUTRI-051 (`LibraryItemPolicy` contexts): assistant drafts only, coach publishes/deletes own, owner all; other org → 404; forbidden → 403 page.
- i18n `es` + `en` (`panel_library.*` and `panel_blocks.*` extended), request specs, PORO/query specs, manual chapters + screenshots, vision/contract/schema docs.

### Out of scope
- Applying blocks to a client calendar (NUTRI-053); AI (055/056); image upload/generation (058); food CRUD in the panel; drag-and-drop; JS e2e (Playwright, NUTRI-066); per-client targets (blocks are client-agnostic; the target lives on the block).

## Closed decisions (defaults, provisional → AUTOPILOT.md)
- Target persisted on the block (`blocks.target` jsonb, additive) instead of an unsaved editor field: a «día tipo de 2 400 kcal» keeps its target and the deviation survives a reload; one column, no new table.
- Live totals via a server preview endpoint (Turbo Stream) — ticket says «calculados por el backend»; same code path as saved totals so they always match the API.
- Franja of a recipe = meal-type tags; untagged recipes match every franja (no migration on recipes; the coach can tag own recipes).
- Deviation bands ±5 % ok / ±10 % warn / beyond off.
- Day editor shows the 4 fixed franjas of `Meal::TYPES`; empty franjas are allowed (no rows saved).
- «Añadir comida guardada» copies the meal's rows (decision `nutrition-blocks-leaf-days-totals-on-read`), never references it.
- Scale only on saved, clean blocks (server-side `ScaleBlock`, copy by default as the API).
- Servings step 0.25, min 0.25, max `BlockRecipe::MAX_SERVINGS`.
- Locale keys in the existing `panel_library.{es,en}.yml` / `panel_blocks.{es,en}.yml`.

## Expected behavior
- Normal: Bloques → Dieta → Días → Nuevo → name → Desayuno «Añadir receta» → «Avena con frutos rojos» ×1 → Comida → «Pollo con arroz» ×1.5 → target 2 000 kcal → the totals panel updates after each change (backend) with deviation → Guardar → the saved day's totals equal the API's `nutrition.totals`.
- Edge: empty library/blocks (empty state + CTA); global recipe (read-only, duplicate to edit); recipe or day in use (delete → alert); assistant (no status/delete controls; forcing → 403); recipe without kcal (totals marked «incompleto»); week day replaced by ticking an occupied day.
- Failure: stale version → 409 banner + reload with the draft kept; validation errors → 422 inline with the submitted rows; other org's block/recipe → 404; scale with unsaved changes → button disabled; scale out of range → alert with the service message.

## Success criteria
- Request spec (acceptance): a day built from library recipes in one POST; the editor page's and the preview's totals equal `BlockSerializer`/`Blocks::NutritionQuery` totals for that block.
- `Blocks::DraftNutrition` spec: draft totals == saved totals for the same rows (meal, day, week), deviation levels.
- Request specs for recipes library (filters, CRUD, ingredients, permissions), editors (meal/day/week, 409/422, permissions), pickers, preview and scale; API spec for `target` and `meal_type`.
- RSpec, RuboCop, Brakeman green; all text via i18n; manual chapters + screenshots updated; API contract §11/§12 and schema doc updated.

## Architectural impact
- Affected services: backend (schema, API §11/§12, backoffice panel), tools/screenshots, docs.
- Referenced decisions: backoffice-erb-propio, pundit-scope-first-then-authorize, permission-matrix-single-poro, blocks-single-table-with-slots, library-on-catalog-tables, nutrition-blocks-leaf-days-totals-on-read.
- Requires a new decision?: no (target column is a small additive field within the existing blocks decision; noted in vision + AUTOPILOT).

## Verification without automated tests
1. `bin/dev up -d`; sign in at `/admin/sign_in` as a demo coach.
2. Biblioteca → Recetas: filter vegano, sin gluten, franja desayuno; create own recipe with 3 foods; duplicate a global one.
3. Bloques → Dieta: day with 4 franjas, change servings and watch totals; set target, scale to 1 800 kcal (copy); week with the day on L–V.
- No visual verification on a real device (headless browser only).

## Risks
- Shared `BlocksController` now serves six kinds: training behaviour must not regress (existing specs stay green).
- Preview endpoint called often: debounced client side, three-query batching, no writes.
- Totals mismatch draft vs saved: single mapping function shared by `NutritionQuery` and `DraftNutrition`.
