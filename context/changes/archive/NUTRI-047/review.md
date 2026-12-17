# Review: NUTRI-047

## Pre-review checks
`bash novaspec/guardrails/review-checks.sh NUTRI-047 master` → EXIT 0, but a **false pass**
(known gotcha `context/gotchas/review-checks-false-pass-macos.md`): BSD awk fails with
`illegal statement` in the `match(..., arr)` block, so the script reports "tasks.md has no
'Files to touch' section — skipping"; there is no root `package.json`, so lint/test are skipped too.

Manual checks:
- Diff non-empty: the change is the uncommitted working tree (27 modified files, +816/-182, plus 26
  untracked files: migration, model, POROs, queries, services, specs, decision).
- Declared files vs diff: every file in `## Files to touch` and `## New files` is present (models
  `block`/`block_slot`/`recipe`, services `save_block`/`duplicate_block`, `Blocks::Schedule`,
  `BlocksQuery`, `BlockSerializer`, both controllers, routes, locales es/en, the 4 docs, migration,
  `BlockRecipe`, `Nutrition::BlockTotals`/`ScaleServings`, `Blocks::NutritionQuery`/
  `NutritionPlansInReachQuery`, `ReplaceRecipes`/`ScaleBlock`/`SaveFromPlanDay`, decision, specs).
  Not declared but justified extractions: `app/domain/nutrition/block_diet.rb` (diet tags/allergens
  PORO), `app/services/blocks/expected_version.rb` (optimistic lock shared by `SaveBlock` and
  `ScaleBlock`, same behaviour as the removed `SaveBlock#check_version`),
  `app/queries/blocks/sessions_in_reach_query.rb` (`client_ids` extracted and reused by the plan
  query, `call` unchanged).
- Evidence re-run in the container: `rspec spec/requests/v1/nutrition_blocks_spec.rb
  spec/requests/v1/nutrition_blocks_boundaries_spec.rb spec/requests/v1/blocks_spec.rb
  spec/requests/v1/blocks_boundaries_spec.rb spec/services/blocks spec/domain/nutrition
  spec/domain/blocks spec/models spec/queries spec/config spec/requests/backoffice/catalog_destroy_spec.rb
  spec/requests/v1/library_recipes_spec.rb` → **709 examples, 0 failures** (NUTRI-046 block suites
  included). RuboCop on the 51 changed/new backend files → no offenses. Full-suite RSpec (2022/0) and
  Brakeman were reported green by the test engineer (not re-run here).

## Spec compliance
- [✓] Additive migration `20261217140000_create_block_recipes.rb`: uuid PK, `block_id` FK
  `on_delete: :cascade`, `recipe_id` FK restrict, `position` int NOT NULL, `servings` float NOT NULL
  default 1.0, `meal_type`/`time` string, `notes` text, timestamps, indexes block_id+position and
  recipe_id. Reversible `change` (`create_table` + `add_index`); no existing table touched;
  `schema.rb` matches.
- [✓] Leaf vs composite: `meal`/`nutrition_day` are `recipe_leaf?` (rows, no slots →
  `block_slot.parent_block.not_composite`); `nutrition_week` is composite with
  `CHILD_KINDS["nutrition_week"] = %w[nutrition_day]` (`wrong_kind` otherwise), `day_offset` 0..6
  (`outside_week`) and one day per offset (`BlockSlot#day_free` → `day_taken`; works within one request
  because `ReplaceSlots` deletes then creates sequentially, and updates lock the parent row).
- [✓] `BlockRecipe` validations: block must be meal/day (`not_nutrition`), servings 0 < s ≤ 50,
  `meal_type` ∈ `Meal::TYPES` and required in a day (`required_in_day`), `time` ~ `Meal::TIME_FORMAT`,
  notes ≤ 1000. Library check in `ReplaceRecipes` with `Recipe.library_for(org)` (draft globals and
  other orgs' recipes → `recipes.outside_library`), ids case-insensitive, malformed list → `invalid_list`.
- [✓] `session_type` only for training (`session_type.training_only`; sport vocabulary check skipped
  for nutrition kinds); `sport` stays optional.
- [✓] Stable order: array order → `position` 0..n-1; reads `order(:position, :id)`; meals grouped by
  `meal_type` in order of first appearance (`BlockTotals#meals`, `group_by` keeps insertion order).
- [✓] `Nutrition::BlockTotals` pure PORO: unrounded `raw` sums, rounded at the edge (kcal integer,
  grams 1 decimal); missing kcal → 0 and `complete: false`; `week` sums its days and averages over the
  days present (`nil` with none).
- [✓] `Nutrition::ScaleServings`: factor from unrounded current kcal, servings × factor rounded to
  0.01 with floor 0.01, `NoKcal` when current ≤ 0 → 422 `recipes.no_kcal`.
- [✓] `diet_tags` via `Rules::RecipeFilter` per pref (vegan satisfies vegetarian), empty → [];
  `allergens` sorted union from `Recipe.with_allergens`; week aggregates all its days' recipes (an
  empty day doesn't wipe tags).
- [✓] `Blocks::NutritionQuery`: 3 batched queries (week slots, recipe rows, recipes with allergens via
  `Preloader` scope) for any number of blocks, also for week children; covered by query-count specs
  (request index and query spec).
- [✓] API: create/update accept the three nutrition kinds and `recipes`; `exercises` on nutrition →
  `exercises.training_only`, `recipes` on training → `recipes.nutrition_only`; `kind` still immutable.
  Summaries gain `nutrition` (null for training); detail of meal/day adds `recipes` (row + recipe
  summary with allergens + row totals) and `meals`; week detail child summaries carry nutrition;
  `recipe_id` filter; `length_days` 1 / 7 via `Blocks::Schedule::ONE_DAY_KINDS`/`WEEK_KINDS`;
  `GET :id/schedule` → 422 `errors.blocks.not_supported` for nutrition kinds.
- [✓] `POST :id/scale`: integer target in 100..10 000 (floats and non-integers → 422), week/training →
  `kind.not_supported`; default draft copy through `DuplicateBlock` (`copied_from_id`, name
  `"%{name} · %{kcal} kcal"` truncated to 120) → 201; `in_place` locks, checks version (409 with
  `current_version`), updates servings, bumps version → 200. Permissions: copy → `create?` with status
  draft (`edit_library`), in place → `update?` (assistant on a published block → 403).
- [✓] `POST from_plan_day`: plan looked up in `NutritionPlansInReachQuery` (view_clients reach, link ≠
  invited) → 404 before `authorize :create?` → 403; one row per meal of the day, servings nil → 1,
  `meal_type` = meal type, `time` = `resolved_meal_times[type]` (defaults without profile),
  `source: "plan"`; day outside 1..7 → `base.plan_day_outside_week`; no meals → `recipes.empty_plan_day`;
  meal without type → 422 (not 500, covered).
- [✓] Duplicate copies `block_recipes` (and `recipe_servings` override for scaling); delete of a day used
  in a week → 422 `in_use` (existing `parent_slots` restrict path).
- [✓] `Recipe has_many :block_recipes, dependent: :restrict_with_error` declared first + FK restrict →
  `Library::DestroyItem` 422; regression specs in `library_recipes_spec.rb` and
  `backoffice/catalog_destroy_spec.rb`; `in_use` messages updated in es/en.
- [✓] Acceptance criterion request spec (`nutrition_blocks_spec.rb:48`): 2 400 → 2 000 kcal copy within
  ±2 %, macros scale, original untouched (servings and version). Edge and failure cases from the
  proposal covered (row without meal_type, `day_taken`, `wrong_kind`, empty day `no_kcal`, draft global
  recipe, vegan+vegetarian → [vegetarian], nuts allergen, non-member 404, plan out of reach 404,
  assistant in place 403, delete used recipe 422), plus role matrices.
- [✓] Docs: API contract §12 (endpoints, scale, from_plan_day, schedule 422), DB schema
  (`BLOCK_RECIPE`), vision note, `context/services/backend.md`, new decision
  `nutrition-blocks-leaf-days-totals-on-read.md`.

## Conventions
- Code and comments in English; every user-facing message goes through i18n with es/en parity
  (`spec/config/nutrition_blocks_i18n_spec.rb` checks the new keys, the scaled name and the
  `block_recipe` subtrees). `ScaleServings::NoKcal`'s literal message is internal and always rescued
  into `recipes.no_kcal`.
- Thin controllers; rules in services (`ReplaceRecipes`, `ScaleBlock`, `SaveFromPlanDay`), pure POROs in
  `app/domain/nutrition` (no Rails dependency besides `Rules::RecipeFilter`, also a PORO), batched query
  objects, serializer receives everything precomputed. Matches the NUTRI-046 structure.
- Mass assignment: `RECIPE_FIELDS` permits only `recipe_id servings meal_type time notes`; client
  `position` ignored; `ReplaceRecipes` slices to known columns; `from_plan_day` strips `kind`/
  `session_type` and slices its own attributes.
- NUTRI-046 specs changed only where behaviour intentionally changed (nutrition kinds now accepted;
  `nutrition: nil` in training summaries) — justified.
- Migration uses `Migration[8.0]`, consistent with the sibling migrations. No dead code or stray prints.

## Decisions
- No conflicts. Consistent with `blocks-single-table-with-slots.md` (same table, slots for the week),
  `library-on-catalog-tables.md` and `permission-matrix-single-poro.md` (same `LibraryItemPolicy` cells),
  `pundit-scope-first-then-authorize.md` (org/block/plan scoped → 404 before `authorize` → 403 in
  `show`, `scale` and `from_plan_day`), `diet-allergies-closed-values.md` (`Profile::DIET_PREFS` +
  `Rules::RecipeFilter::SATISFIED_BY`, allergens from foods). New decision records leaf days with
  `block_recipes` and totals on read, with discarded alternatives.

## Risks
- Transaction safety: `SaveBlock` (incl. `ReplaceRecipes` delete + create and `SaveFromPlanDay`, which
  goes through `SaveBlock.create`) runs in one transaction; `ScaleBlock` wraps the copy (Duplicate +
  rename) or the in-place update (lock, version check, row updates, version bump) in one transaction,
  and a scaled serving > 50 rolls everything back (covered for copy and in place).
- Scaling a day **in place** changes the totals of every nutrition week that references it (days are
  shared). Opt-in by design; see Suggestions.
- Recipe deletion is now refused when a block uses it (intended; same 422 path in API and backoffice).
- Safety net from tasks.md implemented: one new table, reversible migration, NUTRI-046 suites green.

## Blockers
- None.

## Suggestions
- `docs/03-api/contrato-api.md:1529-1531` / `backend/app/services/blocks/scale_block.rb:50-57`: `in_place`
  on a day that is used by one or more nutrition weeks silently changes those weeks' totals. Worth one
  line in the contract (and the future editor, NUTRI-052, could warn using `parent_slots`).
- `backend/app/services/blocks/save_from_plan_day.rb:50`: two meals of the same type at the same time
  (e.g. two snacks) are ordered by `meal.id` (uuid), i.e. arbitrarily; `meals` has no position column,
  so `created_at` as tie-break would keep the plan's order.
- `backend/app/services/blocks/scale_block.rb:77`: `fail_with` passes `min`/`max` interpolation to every
  error, not only `target_kcal_out_of_range`; harmless, but could be scoped to that error.
- `backend/app/controllers/v1/blocks_controller.rb:117-120`: copy mode authorizes `create?` (status draft)
  instead of `duplicate?`; equivalent today because the block is already scoped to the organization
  (`visible?` is always true), matching the spec ("copy = create").
- `backend/app/models/block_slot.rb:53-56`: "one day per offset" is an application check without a DB
  constraint; safe today (updates lock the parent row, creates are new blocks). A partial unique index
  isn't expressible without the parent kind, so accepting it is reasonable.
- `backend/app/services/blocks/save_from_plan_day.rb:39`: like `from_session`, if the client's profile
  sport was deactivated the creation fails with a `sport` 422 (SportReference on create); the coach can
  send `sport` explicitly. Pre-existing pattern from NUTRI-046.

## Verdict
✓ Ready for /nova-wrap
