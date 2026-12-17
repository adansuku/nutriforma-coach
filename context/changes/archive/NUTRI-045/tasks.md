# Plan + tasks: NUTRI-045

## Strategy
First lock the "athletes only see the global catalog" behaviour with regression specs, then add the additive columns and scopes and switch every athlete-facing read to `global`. On top of that, build the org-scoped library API (policy, services, queries, serializers), then docs.

## Files to touch
- `backend/app/models/concerns/catalogable.rb`, `exercise.rb`, `recipe.rb`, `food.rb`, `recipe_food.rb`, `organization.rb`, `user.rb`: associations, scopes, validations.
- `backend/app/services/generate_training_plan.rb`, `generate_nutrition_plan.rb`, `apply_substitution.rb`: global only.
- `backend/app/queries/exercises_query.rb`, `recipes_query.rb`, `backoffice_search_query.rb`, `backend/app/controllers/v1/{exercises,recipes}_controller.rb`, `backend/app/controllers/backoffice/{exercises,recipes,foods,dashboard,ai_review}_controller.rb`, `backend/lib/tasks/catalog.rake`: global only.
- `backend/config/routes.rb`, `backend/config/locales/*.yml`.
- `docs/03-api/contrato-api.md`, `docs/02-datos/esquema-bd.md`, `docs/11-plataforma-entrenador/vision.md`.

## New files
- `backend/db/migrate/*_add_organization_to_catalog.rb`, `*_create_library_favorites.rb`.
- `backend/app/models/library_favorite.rb`.
- `backend/app/domain/nutrition/recipe_macros.rb` (pure PORO).
- `backend/app/policies/library_item_policy.rb`.
- `backend/app/services/library/save_item.rb`, `library/duplicate_item.rb` (+ macro recompute on food change).
- `backend/app/queries/library_query.rb` (or one per kind).
- `backend/app/serializers/library_item_serializer.rb` (or one per kind).
- `backend/app/controllers/v1/library/{exercises,recipes,foods}_controller.rb` (+ shared concern).
- Specs for all of the above.

## Safety net
- Reversibility: additive migrations with `down`; existing global rows get `organization_id NULL`, so behaviour is unchanged.
- What can break: generators/substitution/catalog endpoints if a scope is missed; backoffice forms.
- Rollback plan: revert the PR and roll back the two migrations.

## Characterization tests (or verification)
- [x] Spec: generators only pick published catalog items (existing specs pass before changes).
- [x] Spec: `/v1/exercises`, `/v1/recipes` index/show only expose published items.

## Tasks (15–60 min)
- [x] 1. Migrations (catalog columns + `library_favorites`), models, associations, scopes `global`/`library_for`, `RecipeFood` org validation, `Food` allergens validation — models + model specs.
- [x] 2. Global-only reads: generators, catalog queries/controllers, `ApplySubstitution` (replacement must be global published → 404), backoffice lists/search/counts, `catalog.rake` — with regression specs (private published item never picked/listed/substitutable).
- [x] 3. `Nutrition::RecipeMacros` PORO + spec; recompute private recipes when a food's macros change.
- [x] 4. `LibraryItemPolicy` (matrix cells, draft-only assistant, publish/delete own for coach, global read-only) + policy spec for every role × action.
- [x] 5. `Library::SaveItem`, `Library::DuplicateItem`, favorites; library query with all filters + specs.
- [x] 6. Routes, controllers, serializers, i18n (es/en) + request specs (incl. acceptance: org A recipe invisible to org B → 404 and absent in index; generator ignores it).
- [x] 7. Docs: API contract, DB schema, vision note (Hecho en NUTRI-045).
- [x] 8. Gates: RSpec, RuboCop, Brakeman.
