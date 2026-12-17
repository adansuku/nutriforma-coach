# NUTRI-048: Apply blocks to a client's calendar

## Story
As a coach, I want to apply any saved block (session, week, program, meal, day, week of diet) to real dates of a client, in one call, so that planning 8 weeks takes one gesture and I can undo it.

## Goal
Blocks (NUTRI-046/047) become dated sessions and meals of the client's plans, as a **snapshot with trace** (`origin`, `source_block_id`). Calendar operations (apply, copy, move, reapply, engine draft) are recorded and the last one can be undone.

## Context
Vision `docs/11-plataforma-entrenador/vision.md` §Modelo de datos ("Aplicar un bloque…", "Los planes ganan `origin`…"). Plans are 7-day windows (`starts_on`, days 1–7, `Rules::PlanCalendar`, NUTRI-023). The athlete app reads `GET /training-plans` and takes `list[0]`.

## Scope
### In scope
- Additive columns: `origin` (`engine`|`coach`|`ai`, default `engine`) + `source_block_id` (FK nullify) on `training_plans`, `nutrition_plans`, `sessions`, `meals`; on `sessions`: `name`, `sport`, `notes`, `position`, `calendar_operation_id`; on `session_exercises`: `duration_seconds`, `distance_m`, `intensity`, `rounds`, `notes`, `metrics` (jsonb); on `meals`: `time`, `notes`, `position`, `calendar_operation_id`. New table `calendar_operations`.
- `Calendar::ApplyBlock` service (day / week / program / range by tiling, optional weekdays), modes `replace`/`append`, `dry_run` preview of conflicts.
- Copy a date range to one or more target dates (duplicate week, "copy week to…"), move a session/meal to another date, undo the last operation, explicit reapply of an apply operation.
- Point edits of the assigned plan (session, its exercises, meal; delete) without touching the block.
- Diet mismatch → warning; declared allergen → blocked (422).
- Engine draft for the client: run the rules engine for one week from a date and write it as an operation (`origin: engine`), editable after.
- Coach-side calendar read (`GET …/calendar?from&to`) and operations list.
- Athlete side: plan list puts the current plan first; serializers expose the new fields; a client can open private exercises/recipes that are in their own plan.

### Out of scope
- UI (NUTRI-053), notifications to the client (NUTRI-029/059), AI generation (`origin: ai` is only reserved).

## Closed decisions (defaults, provisional where noted)
- **Week grid**: a date goes to the client's plan (of that type) whose window covers it; otherwise a new plan whose `starts_on` sits on the 7-day grid anchored on the client's latest plan of that type (else of the other type, else the ISO Monday of the date). Pure PORO `Calendar::WeekGrid`. New plan: `origin` of the operation, `status: active`, `week = max(week)+1` (creation ordinal).
- **Nutrition targets** of a new coach plan: copied from the client's latest nutrition plan; else engine targets for the profile; else null.
- **Expansion**: `Blocks::Schedule` expands training sessions (unchanged output) and, for nutrition kinds, `nutrition_day`/`meal` leaves; tiling repeats the block every `length_days` from `starts_on` up to `until` (inclusive, entries after it are cut); `weekdays` (ISO 1–7) filters entries. Max span 364 days.
- **Replace**: training → removes the date's existing sessions; `nutrition_day`/`nutrition_week` → removes the date's meals; `meal` block → removes only meals of the same type. **Completed items are never removed** (kept and reported). Append adds after existing items (`position`).
- **Conflicts / dry-run**: same request with `dry_run: true` writes nothing and returns `conflicts` (per date: existing items, origin, completed), `warnings`, `blocked`, plus counts. Without dry-run, the response carries the operation + the same report.
- **Allergens**: recipe allergens ∩ client allergies ≠ ∅ → 422 `allergen_conflict` (also listed in dry-run `blocked`). Diet (`Rules::RecipeFilter` rules) or sport mismatch → `warnings`, applied anyway.
- **Who**: writes need `assign_plans` (owner all, coach own clients; assistant 403); reads need `view_clients`. Client must be an **active** link (otherwise 422 `client_not_active`); other org / out of scope → 404. Block must be in the org; **draft or published** both apply (the coach applying is the human review).
- **Operations** (`calendar_operations`): kind `apply|copy|move|reapply|engine_draft`, payload with created ids and a full snapshot of removed rows (restored **with their original ids**) and moves. **Undo** = latest not-undone operation of the client (a stack: undo repeatedly), deletes rows it created (except completed ones, reported), restores removed rows, deletes plans it created that end up empty. Row lock on the coach link serialises operations.
- **Reapply**: only for apply/reapply operations not undone; replaces the still-existing, not-completed rows of that operation with the block's current content on the same dates; new undoable operation.
- **Move**: one session or meal to another date (can change plan); completed → 422 `completed_item`.
- **Edits** are not operations (not undoable); undoing an operation removes its rows even if edited later.
- **Engine draft**: training and/or nutrition for one week from `starts_on`, built with the engine's pure builders (no generator persist); unsupported sport → 422. No publish step: what the coach writes is visible to the client (same as an apply).
- **Plan list (athlete)**: order by "started" first (`starts_on <= today` or null), then `starts_on desc`, `week desc`; upcoming plans after.
- `sessions.type` accepts `Session::TYPES` ∪ `Sport::SESSION_TYPES`. Training `days` entries gain `session_ids` (all sessions of the day); `session_id` stays the first.

## Expected behavior
- Normal: applying an 8-week program on 2027-01-04 creates 8 training plans with dated sessions in one call; `POST …/calendar/undo` deletes them.
- Edge: overlapping engine plans, append on a day with sessions, meal block in replace, `until` cutting mid-week, completed items, editing the block after applying (plan unchanged).
- Failure: allergen 422; other org 404; assistant 403; invited/archived link 422; span > 364 days or bad dates 422; nothing to undo 422.

## Success criteria
- Acceptance: 8-week program → 8 weeks of dated sessions in a single call; undo reverts it (DB back to previous rows).
- RSpec green; API contract (§13), schema doc, vision updated; all messages via i18n (es/en).

## Architectural impact
- Affected services: backend.
- Referenced decisions: `blocks-single-table-with-slots`, `nutrition-blocks-leaf-days-totals-on-read`, `plan-calendar-in-backend-tz-header`, `permission-matrix-single-poro`, `pundit-scope-first-then-authorize`.
- Requires a new decision?: yes — calendar operations log with snapshot payload for undo.

## Verification without automated tests
1. Coach creates a 2-week program, `POST /v1/organizations/:org/clients/:id/calendar/apply` with `dry_run: true`, then without.
2. Athlete `GET /v1/training-plans` → current plan first, sessions with `origin: coach`.
3. `POST …/calendar/undo` → plans gone.

## Risks
- Plan list order change breaks athlete expectations: kept backward compatible for engine-only users (their plans start ≤ today); covered by specs.
- Large payloads in `calendar_operations.payload`: bounded by the 364-day span.
