# NUTRI-054: the client sees and follows the coach's plan

## Problem
The athlete app paints coach plans like engine plans: no coach notes on exercises/meals, no
sport metrics, only one session per day, no way to skip or give feedback, substitutions always open.

## Decisions (closed; defaults, provisional where noted)
- Feedback lives in a new table `session_feedbacks` (user_id, session_id without FK like
  completions, plan_id, skipped bool, rpe 1..10 null, comment text ≤1000; unique user+session).
  "Done" stays a Completion. A session is skipped when `skipped` and not completed. Marking it
  done (any path) resets `skipped`; unmarking clears `rpe` and keeps the comment. Skipping removes
  the session completion (exercise marks stay).
- Substitutions: `allow_substitutions` boolean NOT NULL default true on `blocks` (leaf kinds:
  training_session, meal, nutrition_day), `sessions`, `meals`. Copied on apply / copy / reapply /
  duplicate / save-as-block; editable in the block editor and in the calendar's point edit.
  Default true keeps today's behaviour (provisional).
- Skipped sessions are not protected from a coach's replace (only completed ones, as today).
- Texts for sport metrics are translated by the backend; the app computes nothing.

## API contract (athlete, /v1)
- `PUT /v1/sessions/:id/feedback` body `{ status: "done"|"skipped", rpe?: 1..10|null, comment?: string|null }`
  Full replacement of rpe/comment (absent = null). rpe with "skipped" is ignored (stored null).
  200 `{ session_id, completed, completed_at, skipped, feedback: { rpe, comment } | null }`.
  Other user's session → 404. Invalid status/rpe/comment → 422 `{ error }`.
- `DELETE /v1/sessions/:id/feedback` → back to pending (no completion, no feedback row). Same body.
- `GET /v1/training-plans/:id` sessions add: `skipped`, `feedback` ({rpe, comment}|null),
  `allow_substitutions`; exercises add `prescription: [{ key, label, value }]` (rounds, duration,
  distance, intensity, sport metrics; already formatted strings, translated; sets/reps/rest are
  not repeated, except `sets` when there are no reps; rpe not repeated when the `rpe` column is
  set, which is then included as one item). `notes`, `origin` already exist.
- `GET /v1/nutrition-plans/:id` meals add: `allow_substitutions`, `kcal` (recipe kcal × servings,
  rounded integer). `notes`, `servings`, `origin` already exist.
- `POST …/substitute` on a locked session/meal → 422 `{ error }` (i18n), nothing written.
- Blocks API (`/v1/organizations/:id/blocks`) accepts and returns `allow_substitutions`;
  client calendar items return `allow_substitutions`, sessions also `skipped`, `feedback`, and
  point edits accept `allow_substitutions`.

## Web /admin (coach)
- Block editor (leaf kinds) and calendar session/meal point edit: checkbox
  «El cliente puede cambiar ejercicios/recetas».
- Client file `/admin/panel/clients/:id`: section «Sesiones recientes» (last 14 days up to today,
  sessions done or skipped or with a comment: date, name, state, RPE, comment), only for an active
  link and within the existing view_client_data scope.
- Calendar session card: «Omitida» badge, RPE and a comment marker; session edit page shows the
  client's feedback in full.

## App (athlete only)
- Hoy: all sessions of today (not just the first), coach-plan tag, skipped state, meal `kcal`.
- Session screen: coach notes (session and exercise), prescription line, «Cambiar» hidden when
  not allowed (with a short hint), RPE (1–10) + comment once done, «No la he hecho» (skip) with
  optional comment, undo.
- Meal screen: coach notes, `kcal` with servings, «Cambiar» hidden when not allowed.
- Everything via i18n (`mobile/src/i18n/es.ts`), reduced motion respected.

## Out of scope
Notifications (029/059), check-in review (061), coach screens in mobile.

## Success
A linked client sees the applied plan; their done/skipped + RPE + comment show on the coach's
client file. Gates green.
