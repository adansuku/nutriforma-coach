# Plan completion as an event table (`completions`), not `completed_at` columns

**Date**: 2026-12-16

## Context
NUTRI-024 lets the athlete mark exercises, sessions and meals of the plan as
done, feeds `workouts_done` in `GET /v1/checkins/prepare` and the "X of Y
kcal" consumed of the day. The plan rows are not stable: `GenerateTrainingPlan`
and `GenerateNutritionPlan` regenerate the same week **in place**
(`sessions.destroy_all` / `meals.destroy_all`, then recreate), e.g. when the
profile changes. One acceptance criterion is that regenerating the plan must
not erase what the user already did. The MVP 3 AI also needs an adherence
signal, the same way `substitutions` gives it a preference signal.

## Decision
Completion is stored as a separate event table, `completions`: one row per
`(user_id, kind, entity_id)` (unique index, so `PUT` is idempotent), with
`kind` in `exercise | session | meal`, `entity_id` pointing to the
session_exercise / session / meal **without a foreign key**, plus `plan_id`,
`week`, `day`, `catalog_id` (exercise or recipe at marking time), `source`
(`user | auto`) and a macro snapshot for meals. Because nothing references the
plan rows, the events survive the `destroy_all` of a regeneration, and
`workouts_done` is counted by `plan_id` (distinct days with a `session`
completion), so it does not drop. Unmarking **deletes** the event (no
soft-delete): it is the user correcting a mistake, the current state is the
truth; the history being protected is the one against regeneration.
Marking the last pending exercise creates the session completion with
`source: auto`; unmarking an exercise removes it only if it was `auto`.

## Alternatives considered
- **`completed_at` column on `sessions`, `session_exercises` and `meals`**
  - Pros: simplest schema and queries; state lives next to the row; FK
    integrity for free.
  - Cons: lost on every in-place regeneration (the rows are destroyed), which
    breaks the acceptance criterion and silently lowers `workouts_done`; no
    snapshot of what was eaten for MVP 3.
- **Event table with FK to the plan rows (`on_delete: :nullify`/`cascade`)**
  - Pros: referential integrity.
  - Cons: `cascade` loses the history exactly like the column; `nullify`
    keeps orphan rows that can no longer be matched to anything, and needs
    one nullable FK per kind.
- **Append-only log with soft-delete on unmark** (keep every mark/unmark)
  - Pros: full audit trail of the user's corrections.
  - Cons: no real consumer for the corrections yet; every read has to filter
    the latest state per entity. Can be added later without changing the
    API contract.

## Consequences
- No referential integrity on `entity_id`/`plan_id`: completions of a plan
  whose rows were regenerated keep the old ids and no longer show as
  `completed` on the new rows; they still count for `workouts_done` and stay
  as history for MVP 3. Cleanup, if ever needed, is by `plan_id`.
- The plan serializers load the plan's completions in one query
  (`Completion.for_plan(plan).by_entity`) and add `completed`/`completed_at`
  to each row; the consumed of the day (`DayIntakeQuery`) uses the **current**
  recipe of the marked meals, while the snapshot on the event is for history.
- Unmarking erases the event: the AI sees the final state, not the
  corrections.
- Same pattern as `substitutions` (overwrite/derive state, keep the signal as
  an event); see decision 3 in `docs/07-decisiones/decisiones-modelado.md`.
