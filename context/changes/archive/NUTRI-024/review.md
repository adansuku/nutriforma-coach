# Review: NUTRI-024

## Pre-review checks
`bash novaspec/guardrails/review-checks.sh NUTRI-024 master` → exit 0.

```
✓ Diff is non-empty.
awk: syntax error at source line 5  (3-arg match() is gawk-only; macOS ships BSD awk)
ℹ︎ tasks.md has no 'Files to touch' section — skipping declared-files check.
ℹ︎ No lint script — skipping.
ℹ︎ No test script — skipping.
```

The declared-files check was skipped because of the awk error, so it was checked by hand: every file in
`## Files to touch` is in the diff except `backend/config/locales/es.yml`. That file is listed as conditional
("si hay mensajes nuevos"), and the backend adds no new user-facing messages. The backend and mobile gates
were not rerun, because the script doesn't require it. The caller reported them green on this branch: rspec
416/0, rubocop clean, brakeman 0, mobile typecheck, lint, 187 tests and expo export OK.

## Spec compliance
- [✓] `completions` table: additive, reversible `create_table`. It has all the proposal's columns, no FK on
  `entity_id`, a unique index `[user_id, kind, entity_id]` and an index `[user_id, plan_id]`
  (`backend/db/migrate/20261216100000_create_completions.rb`). `schema.rb` moving to `Schema[8.1]` matches
  the Gemfile.lock (rails 8.1.4.1).
- [✓] `Completion` model with validations, `for_plan`, `by_entity` and `workout_days`; `User has_many :completions, dependent: :destroy`.
- [✓] `ToggleCompletion`: mark and unmark are both idempotent (find first, then `create_or_find_by!` inside a savepoint).
  - Auto rule: marking the last pending exercise creates the session completion with `source: "auto"`.
  - Unmarking an exercise removes the session completion only if `source: "auto"`.
  - Marking a session by hand doesn't touch its exercises.
  - Meals get a macro snapshot.
  - A session row lock serializes concurrent exercise marks.
- [✓] 6 PUT/DELETE `completion` routes, with response shapes exactly as in the proposal.
- [✓] Authorization: each controller scopes the row to `current_user` first (`owned_*`, so a foreign or missing id gives 404),
  then `authorize record, :complete?`, plus `after_action :verify_authorized`. This follows
  `pundit-scope-first-then-authorize.md`. Without a token the request gets 401 from `BaseController`. The new
  `SessionPolicy#complete?` and the extracted `owner?` helpers are consistent.
- [✓] Detail serializers are additive: every session, exercise and meal gets `completed` and `completed_at`.
  - Completions are loaded with one query per plan.
  - `intake_by_day` covers every meal day.
  - The list endpoints are unchanged, and specs cover this.
- [✓] `DayIntakeQuery`: consumed = current recipe × servings of the meals marked in this plan, so it follows a
  substitution; target = the plan's targets. It is the single source of "X de Y kcal" for both the plan detail
  and the meal toggle response.
- [✓] `GET /v1/checkins/prepare`: `workouts_done` = distinct days with a `session` completion for the latest
  plan's `plan_id`. A spec covers that it survives regenerating the same week.
- [✓] Mobile:
  - Typed API: `plans.ts` and the new `completions.ts`.
  - `CheckButton`: 48 px target, `checkbox` role with checked/busy state, and a pop animation that is skipped
    under `useReducedMotion`.
  - Training screen: per-exercise check, a sticky «Siguiente: …» / «Terminar: …» button, and «Marcar entreno
    como hecho» / «Entreno completado».
  - Nutrition screen: per-meal check and consumed/target ring and bars from `intake` / `intake_by_day`.
  - Hoy: done state per step and consumed kcal.
  - Check-in: pre-filled from `prepare.workouts_done`.
- [✓] Optimistic update with rollback, scoped to the toggled item, plus the i18n warning `common.completionError`.
  An in-flight guard (`useInFlight`) ignores double taps. Tests cover mark, unmark, rollback, double tap, reopen,
  and a manual session mark with its rollback.
- [✓] Docs: `esquema-bd.md` (COMPLETION), `contrato-api.md` (completion endpoints), the client manual
  (`hoy.md`, `check-in.md`) with regenerated captures (`screens.json`, `seed.mjs`), and the new decision
  `completion-events-table.md`.
- [✓] All 4 success criteria are covered by request specs and screen tests: persist and reopen, `workouts_done`
  pre-filled, history survives regeneration, "X de Y kcal" taken from the API.

## Conventions
- i18n:
  - Every new mobile user-facing string goes through `t()` with keys in `mobile/src/i18n/es.ts`.
  - The backend adds no new user-facing strings.
  - 404 bodies reuse the existing `error.message` from `ApplicationController#not_found`, which is not
    localized. This pattern already exists on master and the substitute endpoints use it too.
- Code and comments are in English. The routes comment added in `backend/config/routes.rb:65` is in English;
  the comments around it are older Spanish ones.
- Style is consistent with the surrounding controllers, serializers, policies and screens. No dead code or
  leftover debug output.
- Nit: `backend/db/migrate/20261216100000_create_completions.rb:1` has no `# frozen_string_literal: true`,
  while the previous migration has it. RuboCop passes, so the cops don't require it.

## Decisions
- No conflicts.
  - `completion-events-table.md` (new) matches the implementation.
  - `pundit-scope-first-then-authorize.md` is followed.
  - `plan-day-computed-in-mobile.md` is respected: the screens still use `planDayIndex`, and the backend works with plan `day`.
  - The change also follows decision 3 in `docs/07-decisiones` (state plus an event).

## Risks
- Out-of-order responses (mobile): two exercise toggles of the same session in flight at once. Each answer
  overwrites the session state with the snapshot it saw.
  - Example: mark A, then quickly mark B (the last one). B's answer arrives first with `session.completed: true`.
    A's answer arrives later with `false` and overwrites it.
  - Result: the footer shows the session as pending until the plan is reloaded. The same happens with
    `withDayIntake` when two meals of the same day are toggled at once. The server state is correct; only
    the screen is stale.
  - Not a blocker.
- `ToggleCompletion#find_or_create` (`backend/app/services/toggle_completion.rb:67-72`): if the session was
  already auto-completed, a manual `PUT /sessions/:id/completion` returns the existing row and keeps
  `source: "auto"`. Unmarking an exercise afterwards then reopens a session the user had also marked by hand.
  The UI can't reach this, because the «Marcar entreno» button only shows while the session is pending.
  It is an API-level edge of the proposal's "sesión marcada a mano sigue hecha" rule.
- `workouts_done` can exceed `workouts_planned` if a regeneration reduces the training days, because stale
  `session` completions of removed days still count.
  - This matches the decision ("they still count for `workouts_done`").
  - The check-in form already offers the pre-filled value above the usual range.
  - `CheckinContext#completion_ratio` can then be greater than 1.0.
- Brief UI state while the last exercise request is in flight: the footer shows «Marcar entreno como hecho»
  until the response marks the session as completed. Tapping it then sends a manual PUT that races the auto
  completion. Harmless.
- The safety net from tasks.md is implemented: reversible migration, additive JSON, completions preloaded in
  one query (with query-count specs), and a regression spec for regeneration.
- AUTOPILOT.md is local and git-excluded, and has no NUTRI-024 note about the provisional plan `day`, although
  the proposal's closed decisions mention one. It is local bookkeeping only and doesn't affect the PR.

## Blockers
- None.

## Suggestions
- Mobile: ignore stale completion responses. Options: track a per-session or per-day request sequence and apply
  only the latest answer, or re-read the session state from the newest response only.
- Backend: in `ToggleCompletion#mark` for `kind == "session"`, upgrade an existing `auto` row to
  `source: "user"`, so a later manual mark is kept when an exercise is unmarked. Add a spec for it.
- Guardrail: make `novaspec/guardrails/review-checks.sh` portable to BSD awk, for example with `grep -oE`
  instead of gawk's 3-arg `match()`. Today the declared-files check is silently skipped on macOS.
- Add `# frozen_string_literal: true` to the new migration for consistency.

## Verdict
✓ Ready for /nova-wrap
