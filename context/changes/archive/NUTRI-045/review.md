# Review: NUTRI-045

## Pre-review checks
`bash novaspec/guardrails/review-checks.sh NUTRI-045 master` → exit 0.

```
✓ Diff is non-empty.
awk: syntax error at source line 5
 context is
	      if (match($0, >>>  /[`"]?([\.a-zA-Z0-9_\/-]+\.[a-zA-Z0-9]+)[`"]?/, <<<
awk: illegal statement at source line 5
awk: illegal statement at source line 5
ℹ︎ tasks.md has no 'Files to touch' section — skipping declared-files check.
ℹ︎ No lint script — skipping.
ℹ︎ No test script — skipping.
```

The declared-files check was skipped because the script's 3-argument `match()` is gawk-only (macOS BSD awk). Verified by hand: every file under `## Files to touch` is in the diff except `backend/app/models/exercise.rb` and `backend/app/models/recipe.rb`. That is justified, because the associations and scopes live in `Catalogable`. Backend gates were run by hand in the dev container:
- RSpec: 1546 examples, 0 failures (line coverage 96.14%)
- RuboCop: 396 files, no offenses
- Brakeman: 0 warnings

## Spec compliance
- [✓] Additive migrations: `organization_id`/`created_by_id` (FK `on_delete: :nullify`)/`copied_from_id` (no FK) on the 3 catalog tables. `library_favorites` has a unique `(user_id, item_type, item_id)` index. Both migrations use `change` and are reversible, and existing rows stay global.
- [✓] `Catalogable`: `belongs_to :organization/:created_by`, scopes `global` and `library_for(org)` (global published ∪ everything of org), favorites `dependent: :delete_all`. `Organization has_many` the 3 kinds (`restrict_with_error`).
- [✓] Global-only reads: both generators, `ExercisesQuery`/`RecipesQuery` defaults, `V1::ExercisesController#show`, `V1::RecipesController#index/show`, `ApplySubstitution` (replacement must be `global.published`, else 404, which closes the previous any-id hole), backoffice lists/finders/search/dashboard/AI-review counts, and `catalog.rake` lookups. A grep of `app/` and `lib/` finds no remaining unscoped catalog read.
- [✓] `RecipeFood` validation: food must be global or belong to the recipe's org.
- [✓] `Nutrition::RecipeMacros` is a pure PORO: nil counts as 0, it divides by `base_servings`, and kcal is rounded to an integer and grams to 1 decimal. Private recipes are recomputed on a food macro change from the library API, the backoffice foods update and `catalog.rake`.
- [✓] API under `/v1/organizations/:organization_id/library/{exercises,recipes,foods}`: index (with all filters), show, create, update, destroy, duplicate, and PUT/DELETE favorite. Recipe `foods` replace the ingredients and macros are always computed. Food `source: own` and `image_origin: own` are forced.
- [✓] Response fields: status, origin, organization_id, created_by_id, copied_from_id, favorite, updated_at. Recipes add allergens, and the recipe detail adds foods.
- [✓] Permissions follow the matrix cells: assistant drafts only, coach `:own` for publish/delete, no creator means owner only. Status codes: non-member or other org → 404, global item on PATCH/DELETE → 403 `global_read_only`, in-use on DELETE → 422 `in_use`.
- [✓] Duplicate: the copy is a draft in this org, with `created_by` = user and `copied_from_id` set. Recipes copy their `recipe_foods`, with global foods still referenced.
- [✓] Success criteria: the org A/B isolation request spec, the generator regression spec (`library_isolation_generators_spec.rb`), the role × action policy spec, scope specs, the PORO spec, and RSpec, RuboCop and Brakeman all green.
- [✓] Docs: `docs/03-api/contrato-api.md` §11, `docs/02-datos/esquema-bd.md`, `docs/11-plataforma-entrenador/vision.md` ("Hecho en NUTRI-045"), `context/services/backend.md`, and the new decision `context/decisions/library-on-catalog-tables.md`. There is no UI, so the user manual does not apply.

## Conventions
- Code and comments are in English. Every user-facing message goes through i18n (`errors.library.*`, `activerecord.errors…outside_library`, `invalid_list`), in both es and en.
- Thin controllers, with service objects (`Library::SaveItem`, `DuplicateItem`, `DestroyItem`, `ReplaceIngredients`, `RecomputeRecipeMacros`, `Favorites`), query objects (`Library::*Query`) and a serializer, in line with the repo's patterns.
- Small deviations from the plan's file layout, all harmless: the controllers are `v1/library_{exercises,recipes,foods}_controller.rb` plus a shared `LibraryItemsController` base class, not `v1/library/*` with a concern.
- No dead code or stray prints were found.

## Decisions
- `library-on-catalog-tables.md` (new): implemented as described.
- `permission-matrix-single-poro.md`: matrix unchanged. The policy only reads `can?`/`scope_for`.
- `pundit-scope-first-then-authorize.md`: followed. The org is looked up through `current_user.organizations` and the item through `library_for(org)`, so the scope runs first (404) and `authorize` second (403). `verify_authorized` is on.
- `diet-allergies-closed-values.md`: private foods validate allergens against `Profile::ALLERGIES`.
- `unaccent-search-extension.md`: the `q` filter uses `unaccent(name) ILIKE unaccent(...)` built with Arel.
- No conflicts.

## Risks
- Leak of private content to athletes: mitigated by the `global` scope on every athlete path and by the regression specs (`library_isolation_*`) on the generators, `/v1` catalog, substitutions and backoffice.
- `ApplySubstitution` now rejects draft replacements as well (404). This is an intended behaviour change, covered by spec.
- `Organization` now refuses `destroy` while it owns library items (`restrict_with_error`). No code path destroys organizations today.

## Blockers
- None.

## Suggestions
- `backend/app/services/library/duplicate_item.rb:25` + `backend/app/models/food.rb:21`: global foods keep free-text allergens from the backoffice form. Duplicating a global food whose allergens are outside `Profile::ALLERGIES` gives a 422 on `duplicate`, because the closed-values validation fires on the new org-owned copy. Seed foods are safe (their values are all in the closed set). Consider filtering the unknown values on copy, or adding a spec that documents the 422.
- `backend/app/services/library/duplicate_item.rb:25`: a duplicated global food keeps its original `source` (e.g. `usda`), while foods created through the library are forced to `own`. Decide whether the copy should be `own`, then document it either way.
- `backend/app/services/library/duplicate_item.rb:41`: a duplicated global recipe gets its macros recomputed from its foods, so they can differ from the source's hand-entered macros. This matches the decision ("private recipes compute"). It could be mentioned in the API contract §11 duplicate section, so coaches are not surprised.
- `backend/config/locales/en.yml`: es.yml adds attribute names (`exercise.name/type/level/image_url/status`, `food.name/status`, `recipe.name/image_url/status`) that en.yml lacks. English falls back to humanized names, but parity would be cleaner.
- `novaspec/guardrails/review-checks.sh:46`: the 3-argument `match()` is gawk-only, so the declared-files check is silently skipped on macOS. This is framework tooling, outside this ticket's scope.
- The working tree has an uncommitted `context/changes/active/NUTRI-045/tasks.md` change (tasks 7 and 8 checked). Include it in the wrap commit.

## Verdict
✓ Ready for /nova-wrap
