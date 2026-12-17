# Plan + tasks: NUTRI-052

## Strategy
Orchestrator lays the routes. Then two parallel tracks: backend domain (target column, `meal_type` filter, `Blocks::DraftNutrition`, API) and the recipe library UI (independent of the domain changes except the `meal_type` filter param). Then the nutrition block editors over the new domain pieces. Then a test audit + gates, then docs (manual + screenshots, vision/contract/schema).

## Files to touch
- `backend/db/migrate/*_add_target_to_blocks.rb`, `backend/app/models/{block,recipe}.rb`, `backend/app/services/blocks/{save_block,scale_block}.rb`, `backend/app/serializers/block_serializer.rb`, `backend/app/controllers/v1/blocks_controller.rb`, `backend/app/queries/library/recipes_query.rb`, `backend/app/queries/blocks/{nutrition_query,draft_nutrition}.rb`
- `backend/config/routes.rb`
- `backend/app/controllers/backoffice/panel/{library_recipes,recipe_food_pickers,blocks,block_pickers}_controller.rb`, `concerns/backoffice/panel/block_editor_form.rb`
- `backend/app/views/backoffice/panel/{library_recipes,blocks,block_pickers}/**`
- `backend/app/javascript/controllers/*` (nutrition editor / preview, recipe ingredients)
- `backend/config/locales/panel_library.{es,en}.yml`, `panel_blocks.{es,en}.yml`, `es.yml`/`en.yml` (recipe tag labels, errors)
- `backend/spec/**`
- `tools/screenshots/{screens.json,seed}`, `docs/manual/entrenador/{biblioteca,bloques}.md`, `docs/11-plataforma-entrenador/vision.md`, `docs/03-api/contrato-api.md`, `docs/02-datos/esquema-bd.md`

## Safety net
- One additive nullable column (`blocks.target`), reversible migration. Rollback = revert the PR (+ rollback migration).
- Can break: training block editors (shared controller/JS), API blocks payload (new key only).

## Tasks
- [x] T1 Routes for recipes library, food picker, recipe picker, nutrition preview and scale (orchestrator)
- [x] T2 Backend domain: `blocks.target` (+ API, serializer, ScaleBlock), `Recipe::MEAL_TAGS` + `meal_type` filter (+ API), `Blocks::DraftNutrition` with deviation, specs (backend-engineer)
- [x] T3 Recipe library UI: list/filters/photos, own recipe form with ingredients + food picker, duplicate/delete/favourite, library tabs, request specs (ui-engineer) — parallel with T2
- [ ] T4 Nutrition block editors: list tabs Entreno/Dieta, meal/day/week editors, recipe & saved-block pickers, live preview endpoint, target + deviation, scale action, request specs incl. acceptance criterion (ui-engineer)
- [ ] T5 Test audit + gates (test-engineer)
- [ ] T6 Docs: manual chapters + screenshots, vision, API contract §11/§12, schema doc (docs-writer)
- [ ] T7 Review + wrap (orchestrator)
