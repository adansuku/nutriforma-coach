# NUTRI-046: Bloques reutilizables de entrenamiento (sesión, semana, programa)

## Story
As a coach (owner/coach/assistant of an organization), I want to save training sessions, weeks and programs as reusable blocks that compose each other, so that I build a 4-week program from saved sessions without re-entering exercises.

## Goal
`blocks` (one table, `kind`) + `block_exercises` (session items) + `block_slots` (composition), with an org-scoped API (CRUD, duplicate, simple versioning, save-from-session, search/filters, schedule preview) under the same permission cells as the library.

## Scope
### In scope
- Migration (additive): `blocks` (uuid; `organization_id` NOT NULL FK; `kind`; `sport` null; `session_type` null; `name`; `description`; `tags varchar[]`; `status` draft|published; `source` manual|plan|ai default manual; `created_by_id` → users `on_delete: :nullify`; `copied_from_id` (no FK); `source_session_id` (no FK); `version` int default 1 NOT NULL; timestamps; indexes org+kind, tags GIN). `block_exercises` (block FK cascade, exercise FK **restrict**, `position`, `sets`, `reps` string, `duration_seconds`, `distance_m`, `intensity` string, `rest_seconds`, `rounds`, `notes`, `metrics jsonb {}`). `block_slots` (`parent_block_id` FK cascade, `child_block_id` FK **restrict**, `day_offset`, `position`; index parent+day_offset+position).
- `Block::KINDS` = training_session, training_week, training_program, meal, nutrition_day, nutrition_week (column ready for NUTRI-047); this ticket's API accepts only the three training kinds.
- Sport metrics: `block_exercises.metrics` keys ⊆ the block's sport `metrics` (`sports` table; no sport → `Sport::METRICS`); numeric values (`pace`, `heart_rate_zone` accept short strings ≤ 20). Generic prescription columns are valid for any sport. `sport` validated via `SportReference`; `session_type` ⊆ sport's `session_types` (no sport → `Sport::SESSION_TYPES`).
- Composition rules: week ← only `training_session` children, `day_offset` 0..6; program ← `training_week` or `training_program` children, `day_offset` ≥ 0 and multiple of 7. Session has exercises, no slots; composites have slots, no exercises. Child in the same organization. **No cycles** (a program can't contain itself directly or through descendants); max depth 4.
- Stable order: the request's array order is the order; service renumbers `position` 0..n-1 (per `day_offset` for slots); reads order by `day_offset, position, id`.
- Pure PORO `Blocks::Schedule` (app/domain): expands a block tree into `[{day_offset, session_block_id, position}]` + `length_days` (session 1, week 7, program = max child offset + child length rounded up to weeks).
- API `/v1/organizations/:organization_id/blocks`: `GET` index (filters `q` unaccent on name, `kind` comma list, `sport`, `session_type`, `status`, `source`, `tags` contains all, `exercise_id`, `mine=true`; ordered by name, id), `GET :id` (detail with `exercises` or `slots` + child summary), `POST`, `PATCH :id` (optional `version` → 409 if stale; `exercises`/`slots` replace when sent; `kind` immutable → 422), `DELETE :id` (422 `in_use` if child of another block), `POST :id/duplicate` (draft copy, same name, `copied_from_id`, copies exercises/slots pointing to the same children), `POST from_session` (`session_id`, `name`, optional `description/tags/status/sport`), `GET :id/schedule`.
- Policy: reuse `LibraryItemPolicy` (Block quacks `global?` false / `published?`), cells `edit_library` / `publish_library`.
- `Library::DestroyItem` already maps FK errors → exercise used in a block can't be deleted (422) — regression spec.
- i18n es + en, API contract §12, DB schema, vision note, context/services/backend.md.

### Out of scope
- Applying to the calendar (NUTRI-048), nutrition blocks/`block_recipes` (NUTRI-047), editor UI (NUTRI-051), favorites on blocks, global (staff) blocks, deep copy of children on duplicate, pagination.

## Closed decisions
- `organization_id` NOT NULL: no global blocks yet (relaxing to NULL later is additive). *(default)*
- Permissions = library cells; assistant creates/edits drafts only; publish/delete owner all, coach own. Non-member / other org block / child or exercise out of reach → 404 for the URL block, 422 for referenced ids. *(default)*
- `from_session`: the session's plan owner must be a client of this organization in the user's `view_clients` reach (any link status but `invited`), else 404; needs `edit_library`. `session_type` = session `type` if in sport vocabulary; `sport` = param or client profile sport; `rpe` → `metrics.rpe` when the sport allows it. `source: plan`, `source_session_id` set. *(default)*
- Exercises must be in `Exercise.library_for(org)` (global published or own) → else 422. *(default)*
- Versioning: `version` +1 on each successful update; `version` in body optional (optimistic lock). *(default)*
- Duplicate is shallow (children shared, not copied). *(default)*

## Expected behavior
- Normal: 3 session blocks → week with them on days 0/2/4 → program with that week at offsets 0/7/14/21 → schedule = 12 sessions over 28 days; no exercise re-entered.
- Edge: slot child = parent or an ancestor → 422 `cycle`; week child = week → 422; day_offset 9 in week → 422; metric `rounds` in a trail block → 422; stale `version` → 409.
- Failure: non-member → 404; assistant publishing → 403; delete a session used by a week → 422.

## Success criteria
- Request spec for the acceptance criterion (program of 4 weeks from 3 saved sessions); model, PORO, service, policy and request specs green; RuboCop, Brakeman green.

## Architectural impact
- Affected services: backend. Referenced: `library-on-catalog-tables.md`, `permission-matrix-single-poro.md`, `pundit-scope-first-then-authorize.md`, `sports-catalog-table-i18n-names.md`. New decision: yes — "blocks: one table + slots for composition".

## Risks
- Cycles/deep trees blowing up schedule: cycle check in service + depth cap 4 in the PORO.
- Exercise deletion with blocks referencing it: FK restrict + existing 422 path.
