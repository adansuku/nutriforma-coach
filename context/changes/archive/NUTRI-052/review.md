# Review: NUTRI-052

## Pre-review checks
`bash novaspec/guardrails/review-checks.sh NUTRI-052 master` → exit 0.
- ✓ Diff is non-empty.
- ℹ︎ Declared-files check skipped: the script's `awk` (gawk `match(..., m)`) fails on macOS BSD awk. Checked by hand instead: every path or glob in `tasks.md → Files to touch` shows up in `git diff master...HEAD` (migration, models, services, serializer, V1 controller, queries, routes, four panel controllers + concern, views, JS controllers, locales, specs, screenshots tooling, manual, vision, contract, schema doc).
- ℹ︎ No npm lint or test script. The backend gates were run by hand in the dev container with `RAILS_ENV=test` (separate `nutriforma_test` DB):
  - Full RSpec: **2890 examples, 0 failures**, line coverage 98.72 %.
  - RuboCop: 599 files, no offenses.
  - Brakeman: 0 warnings.

## Spec compliance
- [✓] Schema: nullable `blocks.target` jsonb in an additive, reversible migration (`db/migrate/20261217170000_add_target_to_blocks.rb`). Validated by `Nutrition::BlockTarget` (kcal 100..10 000 integer, grams 0..1 000). On training kinds it is rejected with `not_supported` (`app/models/block.rb:105`). API create/update accept it, summary and detail return it, and `ScaleBlock` scales it (`app/services/blocks/scale_block.rb:73`).
- [✓] Franja filter: `Recipe::MEAL_TAGS = Meal::TYPES` is added to `TAGS`. `RecipesQuery#meal_type` matches recipes tagged with the franja or with no meal tag, and an unknown value matches nothing. It is exposed in API §11.
- [✓] `Blocks::DraftNutrition` + `DraftInput` + `Nutrition::TargetDeviation` (bands 5/10 marked as provisional). They share one row mapping with `NutritionQuery` through `Nutrition::BlockTotals.row`.
- [✓] Recipe library: list, filters, CRUD with ingredients and the food picker, duplicate, favourite, a read-only page for global recipes, and an alert when a recipe in use is deleted.
- [✓] Blocks list: Entreno and Dieta tab groups, kcal and diet/allergen chips. Meal, day and week editors. Recipe and saved-block pickers. Live preview over a Turbo Stream, with no client-side macro math. Scale (copy or in place, 409/422). The unsaved-changes guard disables scale.
- [✓] Acceptance criterion: `spec/requests/backoffice/panel/nutrition_blocks_spec.rb:68`. The totals on the editor page and in the preview equal the API's.
- [✓] i18n es + en, request, PORO and query specs, manual chapters and screenshots, and vision/contract/schema docs are all in the diff.

## Conventions
- Code and comments are in English. User-facing text goes through i18n: a scan of the new ERB and JS found no hardcoded copy apart from the `<kbd>` key names, which follow the existing pattern.
- Controllers stay thin. Domain logic lives in POROs (`Nutrition::BlockTarget`, `TargetDeviation`) and query objects. The NUTRI-051 patterns are kept (whole-block form, 409/422 re-render).
- No dead code or stray debug output found.

## Decisions
- `pundit-scope-first-then-authorize`:
  - `library_recipes`: every member action scopes with `Recipe.library_for(org)` before authorizing.
  - `recipe_food_pickers#foods`: org-scoped `FoodsQuery`.
  - `block_pickers#recipes`: org-scoped `RecipesQuery`.
  - `blocks#nutrition_preview`: recipes come from `library_for(org)` and days from `organization_id`, so another org's ids are ignored (tested).
  - `blocks#scale` in place: scope first.
  - Small caveat on `blocks#scale` in copy mode: see Suggestions.
- `nutrition-blocks-leaf-days-totals-on-read`: respected. Totals are never stored. «Añadir comida guardada» copies the meal's rows. Weeks hold one day per weekday.
- `permission-matrix-single-poro` and `backoffice-erb-propio`: respected (`LibraryItemPolicy` contexts, ERB + Hotwire).
- `blocks-single-table-with-slots` and `library-on-catalog-tables`: respected. `target` is one additive column.
- No conflicts.

## Risks
- Training regressions: the shared `BlocksController` and `block_editor_controller.js` now branch by kind. The training paths keep the same behaviour (`draft_slots(kind)` falls back to `TRAINING_KINDS`; `pickerUrlFor` falls back to `pickerUrlValue`; replacing a day only applies to `nutrition_week`). The NUTRI-051 specs and the full suite pass.
- Safety net from `tasks.md`: the migration is additive and reversible, and the API only gains a key.

## Blockers
- None.

## Suggestions
1. **Saved-block totals can disagree with the API in one edge case.**
   - Where: `backend/app/queries/blocks/draft_nutrition.rb:67` and `:118`, against `backend/app/queries/blocks/nutrition_query.rb:75`.
   - Cause: `DraftNutrition.for_block` (used on the edit page) only keeps recipes that are in `Recipe.library_for(org)`. `NutritionQuery`, which feeds the API and `stored_rows`, loads the saved rows without that filter.
   - Effect: suppose a global recipe already used in a meal or day is later unpublished in the backoffice. The editor then still lists the row, but with no kcal, and leaves it out of the totals. The API keeps counting it.
   - Fix options: for `for_block`, load the recipes without the library filter, or mark the row as out of the library.
2. **`blocks#scale` in copy mode authorizes before it looks up the block.**
   - Where: `backend/app/controllers/backoffice/panel/blocks_controller.rb:87`.
   - It authorizes `create?` before the `block` lookup, which only runs inside `ScaleBlock.call`. The decision says scope first.
   - There is no leak in practice: the 403 doesn't depend on the id, and any member with `edit_library` gets a 404 across orgs (tested).
   - Fix: calling `block` before `authorize` would align the code with the decision.
3. **A failed recipe update discards the result of `invalid_recipe(e)`.**
   - Where: `backend/app/controllers/backoffice/panel/library_recipes_controller.rb:72`.
   - It works today because `ReplaceIngredients` builds the `RecipeFood` with the same `@recipe` instance.
   - Fix: assign it (`@recipe = invalid_recipe(e)`), as `create` does on line 54, to make it robust. There is no update spec for the bad-quantity case (only create, spec `:386`).
4. **The meal picker can add nothing yet announce success.**
   - Where: `backend/app/views/backoffice/panel/block_pickers/blocks.html.erb:48`.
   - A saved meal with no rows produces an empty `<template>`. `addRecipeRows` then adds nothing but still announces «añadido». It is cosmetic.
5. **`AUTOPILOT.md` has no NUTRI-052 entry yet.**
   - The proposal says the provisional closed decisions are noted there. Add the entry during wrap.
6. **The guardrail's declared-files check doesn't run on macOS.**
   - `novaspec/guardrails/review-checks.sh` uses gawk-only `match(..., m)`, so the check silently skips. This is outside the ticket's scope; worth a separate chore.

## Verdict
✓ Ready for /nova-wrap
