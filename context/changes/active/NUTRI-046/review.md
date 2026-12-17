# Review: NUTRI-046

## Pre-review checks
`bash novaspec/guardrails/review-checks.sh NUTRI-046 master` → EXIT 0, but a **false pass**
(known gotcha `context/gotchas/review-checks-false-pass-macos.md`): BSD awk fails with
`illegal statement` in the `match(..., arr)` block, so the script reports "tasks.md has no
'Files to touch' section — skipping"; there is no root `package.json`, so lint/test are skipped too.

Manual checks:
- Diff non-empty: 55 files, +3912/-49 (`git diff master...HEAD`); working tree clean.
- Declared files vs diff: all present (`organization.rb`, `exercise.rb`, `routes.rb`, locales es/en,
  `contrato-api.md`, `esquema-bd.md`, `vision.md`, migration, the 3 models, `Blocks::Schedule`, the 3
  services, `BlocksQuery`, `BlockSerializer`, `V1::BlocksController`, specs) **except
  `backend/app/models/user.rb`**, which was not touched. Justified: `blocks.created_by_id` is nulled by
  the DB FK (`on_delete: :nullify`) and User needs no association (non-blocking, see Suggestions).
- Evidence re-run in the container: `rspec spec/requests/v1/blocks_spec.rb
  spec/requests/v1/blocks_boundaries_spec.rb spec/services/blocks spec/models spec/domain/blocks
  spec/queries/blocks_queries_spec.rb spec/requests/backoffice/catalog_destroy_spec.rb
  spec/config/blocks_i18n_spec.rb` → **453 examples, 0 failures**. Full-suite RSpec (1834/0), RuboCop and
  Brakeman were reported green by the test engineer (not re-run here).

## Spec compliance
- [✓] Additive migration `20261217120000_create_blocks.rb`: `blocks` (org FK NOT NULL, kind, sport,
  session_type, tags varchar[] + GIN, status/source defaults, created_by → users nullify,
  copied_from_id / source_session_id without FK, version default 1, index org+kind), `block_exercises`
  (block cascade, exercise restrict, jsonb metrics), `block_slots` (parent cascade, child restrict,
  index parent+day_offset+position). Reversible `change`; no existing table touched.
- [✓] `Block::KINDS` with the 6 kinds; API only accepts the training ones (`SaveBlock#check_kind_supported` → 422 `not_supported`).
- [✓] Sport metrics: keys ⊆ sport metrics (fallback `Sport::METRICS`), numeric values, `pace`/`heart_rate_zone` short text ≤ 20; `sport` via `SportReference`; `session_type` ⊆ sport vocabulary.
- [✓] Composition: week ← sessions on 0..6; program ← week/program on multiples of 7; session has no slots, composites no exercises; same organization; cycle check via `Blocks::AncestryQuery` (ancestors ∪ self); depth cap 4 counting ancestors (`replace_slots.rb:30`).
- [✓] Stable order: array order → `position` renumbered 0..n-1 (per `day_offset` for slots); reads ordered by `day_offset, position, id`.
- [✓] Pure PORO `Blocks::Schedule` (entries, length_days with week rounding, depth, `TooDeep`); DB side isolated in `Blocks::TreeQuery`, bounded so bad data with a cycle still terminates.
- [✓] API: index with all filters (`q` unaccent, `kind` list, exact filters, `tags` contains-all, `exercise_id`, `mine`), show (exercises or slots + child summary + `length_days`), create, update (optional `version` → 409 with `current_version`; `exercises`/`slots` replace when sent; `kind` immutable → 422), destroy (422 `in_use` when used as a child), duplicate (shallow, draft, `copied_from_id`), `from_session`, `GET :id/schedule`.
- [✓] Policy: `LibraryItemPolicy` reused (Block quacks `global?` false / `published?`); scope first (org via `current_user.organizations`, block via `Block.where(organization_id:)`) → 404, then authorize → 403. `from_session` looks the session up in `Blocks::SessionsInReachQuery` (view_clients reach, link status ≠ invited) → 404 first.
- [✓] Exercise deletion with blocks: `has_many :block_exercises, dependent: :restrict_with_error` + FK restrict → `Library::DestroyItem` 422; regression specs added (`favorites_and_destroy_spec.rb`, `library_exercises_spec.rb`).
- [✓] Acceptance criterion request spec (3 sessions → week on days 0/2/4 → program at 0/7/14/21 → 28 days) in `spec/requests/v1/blocks_spec.rb`; edge (cycle, week-in-week, day_offset 9, `rounds` in trail, stale version) and failure cases (non-member 404, assistant publishing 403, delete in-use 422) covered; role matrix spec present.
- [✓] Docs: API contract §12, DB schema, vision note, `context/services/backend.md`, new decision `blocks-single-table-with-slots.md`.

## Conventions
- Code and comments in English; user-facing messages all through i18n (es + en, parity covered by `spec/config/blocks_i18n_spec.rb`); the only literal message (`Schedule::TooDeep`) is internal and always rescued into `errors.blocks.too_deep`.
- Thin controllers, service objects (`Blocks::SaveBlock` + `ReplaceExercises`/`ReplaceSlots`), pure PORO in `app/domain`, query objects, serializer: matches the repo architecture.
- Mass assignment: `PERMITTED` excludes `organization_id`, `created_by`, `source`, `version`, `copied_from_id`; exercise/slot rows are permitted per field and then sliced to known columns in the services; client `position` is ignored (renumbered).
- Out-of-plan but justified changes: backoffice `exercises/foods/recipes#destroy` now go through `Library::DestroyItem` (with the new `restrict_with_error`, the old `@exercise.destroy` would have returned false and still shown "destroyed"); `Library::SearchFilters` extracted for reuse; `Sport.metrics_for` / `session_types_for` replace `Exercise#allowed_metrics`.
- No dead code, stray prints or leftover imports found.

## Decisions
- No conflicts. Consistent with `library-on-catalog-tables.md` (same permission cells / policy), `permission-matrix-single-poro.md` (cells read from `Organizations::PermissionMatrix`), `pundit-scope-first-then-authorize.md` (scope → 404 before authorize → 403, including `from_session`), `sports-catalog-table-i18n-names.md` (sport via the `sports` table, fallback vocabulary), `unaccent-search-extension.md` (`q` uses unaccent ILIKE). New decision `blocks-single-table-with-slots.md` records the single-table + slots choice with discarded alternatives.

## Risks
- Cross-block concurrency: the cycle/depth check locks only the edited block's row, so two concurrent updates (A gets B as child while B gets A) could each pass. Bounded: `TreeQuery`/`AncestryQuery` cap at `MAX_DEPTH`, so reads end in `TooDeep` (422 on schedule, `length_days: nil` on detail), never an infinite loop. Accepted by the proposal's risk section.
- Exercise deletion is now also refused when a block uses it (intended; same 422 path, backoffice shows an alert).
- Safety net from tasks.md implemented: new tables only, reversible migration, characterization spec for the in-use path extended.

## Blockers
- None.

## Suggestions
- `backend/app/models/block_exercise.rb:36` and `backend/app/models/block.rb:80`: `Sport.metrics_for` / `session_types_for` run a `find_by` per validated row, so saving, duplicating or revalidating a session with N exercises issues N sport lookups. Could memoize per block (e.g. pass the vocabulary from the service). Minor perf.
- `backend/config/locales/es.yml:14` and `:186` (and en equivalents): "4 niveles" is hardcoded; interpolating `Blocks::Schedule::MAX_DEPTH` would avoid drift if the cap changes.
- `backend/app/controllers/v1/blocks_controller.rb:20,108`: `permit(metrics: {})` silently drops a non-object `metrics` (e.g. a string), so the row saves with `{}` instead of returning 422 `metrics.invalid`; the model's `invalid` branch is unreachable through the API.
- `backend/app/services/blocks/duplicate_block.rb:28`: exercise rows are copied without re-checking `Exercise.library_for` (a global exercise unpublished since stays referenced), and the duplicate fails with 422 if the source's sport was later deactivated (`SportReference` validates on create). Consistent with the shallow-duplicate decision; worth a line in the contract if it matters.
- `backend/app/models/user.rb:20-21`: the comment about `created_by_id` being nulled by the FK only mentions library items; could mention blocks (the file was declared in tasks.md but not changed).
- Optional hardening for the concurrency risk above: serialize slot writes per organization (advisory lock) or lock the ancestor rows found by `AncestryQuery`.

## Verdict
✓ Ready for /nova-wrap
