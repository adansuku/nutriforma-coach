# Plan + tasks: NUTRI-047

## Strategy
Data first (additive `block_recipes` migration, model rules for the nutrition kinds), then the pure totals/scaling POROs and the batched nutrition query, then services (save with recipes, duplicate, scale, from plan day), then the API on the existing blocks controller, then tests audit and docs.

## Files to touch
- `backend/app/models/{block,block_slot,recipe}.rb`.
- `backend/app/services/blocks/{save_block,duplicate_block}.rb`, `backend/app/domain/blocks/schedule.rb` (length of nutrition kinds).
- `backend/app/queries/blocks_query.rb`, `backend/app/serializers/block_serializer.rb`.
- `backend/app/controllers/v1/{blocks_controller,block_schedules_controller}.rb`, `backend/config/routes.rb`, `backend/config/locales/{es,en}.yml`.
- `docs/03-api/contrato-api.md` (§12), `docs/02-datos/esquema-bd.md`, `docs/11-plataforma-entrenador/vision.md`, `context/services/backend.md`.

## New files
- `backend/db/migrate/*_create_block_recipes.rb`, `backend/app/models/block_recipe.rb`.
- `backend/app/domain/nutrition/{block_totals,scale_servings}.rb`.
- `backend/app/queries/blocks/{nutrition_query,nutrition_plans_in_reach_query}.rb`.
- `backend/app/services/blocks/{replace_recipes,scale_block,save_from_plan_day}.rb`.
- `context/decisions/nutrition-blocks-leaf-days-totals-on-read.md`.
- Specs for all of the above.

## Safety net
- Reversibility: one new table; `down` drops it. No existing table changes.
- What can break: training blocks (shared model/service/serializer/controller) → the whole NUTRI-046 suite must stay green; recipe deletion in the library/backoffice (now blocked when used by a block, same 422 path).
- Rollback plan: revert the PR and roll back the migration.

## Characterization tests (or verification)
- [x] NUTRI-046 block specs (`spec/requests/v1/blocks*`, `spec/services/blocks`, `spec/models/block*`, `spec/domain/blocks`) green before and after.

## Tasks (15–60 min)
- [x] 1. Migration + `BlockRecipe` model; `Block` (leaf/composite helpers per kind, `session_type` only for training), `BlockSlot` (nutrition_week ← nutrition_day 0..6, one day per offset), `Recipe has_many :block_recipes restrict`; model specs — backend-engineer.
- [x] 2. POROs `Nutrition::BlockTotals` and `Nutrition::ScaleServings` + `Blocks::Schedule` length for nutrition kinds; specs (incl. 2 400 → 2 000 ±2 %) — backend-engineer.
- [x] 3. `Blocks::NutritionQuery` (batched, diet_tags/allergens) + `Blocks::ReplaceRecipes`, `SaveBlock` (all kinds, `recipes`), `DuplicateBlock` (recipes), `Blocks::ScaleBlock`, `Blocks::NutritionPlansInReachQuery` + `Blocks::SaveFromPlanDay`; specs — backend-engineer.
- [x] 4. API: serializer (`nutrition`, `recipes`, `meals`), controller (`recipes` rows, `scale`, `from_plan_day`, `recipe_id` filter, schedule 422 for nutrition), routes, i18n es/en; request specs (acceptance criterion, roles, 404/403/409/422, no N+1) — backend-engineer.
- [x] 5. Coverage audit vs acceptance criteria and permission matrix; full gates — test-engineer.
- [x] 6. Docs: API contract §12, DB schema, vision note, context/services/backend.md, decision — docs-writer.
