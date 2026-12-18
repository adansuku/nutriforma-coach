# NUTRI-061 — Coach review of check-ins and engine adjustments

Type: feature. Services: backend (API + /admin panel), mobile (athlete).

## Problem
With a coach, the weekly adjustment must not be applied blindly.

## Closed decisions (PROVISIONAL defaults, unattended run)

1. **New additive table `checkin_reviews`** (one per check-in of a coached client):
   `checkin_id` (unique FK), `coach_client_id` (FK), `status`
   (`proposed` | `applied` | `modified` | `discarded` | `superseded`), engine proposal
   (`rule`, `delta_kcal` integer percent points, `delta_volume` fraction, `notes`;
   same units as `adjustments`), `comment`, `decided_at`, `decided_by_id` (users, nullable:
   staff support mode), `calendar_operation_id` (nullable).
   An `adjustments` row is created **only** when the coach applies or modifies (with a
   non-null proposal or non-zero values), so `adjustments` keeps meaning "applied change":
   hysteresis, `GET /adjustments` and the solo flow do not change.
2. **Coached = active coach link at check-in time.** Every such check-in gets a review,
   also when the engine proposes nothing (rule null, deltas 0), so the coach can comment.
3. **Nothing changes while `proposed`**: no `Adjustment`, no `RegenerateWeeklyPlansJob`.
4. A new check-in **supersedes** the client's older `proposed` reviews (one pending per client).
5. Decisions:
   - `apply`: the engine's values.
   - `modify`: coach values; kcal −20..+20 (integer %), volume −60..+30 (integer % in the form/service, stored as fraction).
   - `discard`: no adjustment.
   - All three take an optional comment to the client (max 1000 chars).
   - Only a `proposed` review can be decided (row lock); only while the link is active.
   - Permission: `assign_plans` (owner all, coach own). Assistant reads (`view_client_data`),
     gets 403 on deciding. Out of reach / other organization → 404.
6. **Effect of the decision**
   - `engine_plans = true`: apply/modify create the `Adjustment`; all three decisions enqueue
     `RegenerateWeeklyPlansJob` for **that** check-in (`checkin_id:`), discard with zero deltas.
   - `engine_plans = false` (coach plans): apply/modify change the client's **next 7 days**
     (tomorrow..today+7) as one undoable calendar operation (`kind: "adjustment"`):
     kcal → servings of not-completed meals and the targets of their nutrition plans scaled by
     (1 + pct); volume → `sets` of not-completed sessions' exercises (round, min 1), or
     `duration_minutes` for a session with no exercise sets. Completed items never change.
     Nothing to change → no operation; the coach is told. Undo restores the previous values
     (the review stays decided). Discard changes nothing.
7. **Unlinking** (archive by coach or client): the client's `proposed` reviews become
   `discarded` (no comment) and, after commit, `RegenerateWeeklyPlansJob` runs (solo athlete again).
8. **Athlete API**: `POST /v1/checkins` → `{ checkin, adjustment, review }`; `GET /v1/checkins`
   items gain `review`. `review` is `null` for solo athletes (and whenever the link of the
   review is no longer active) and otherwise:
   `{ "status", "comment", "delta_kcal", "delta_volume", "notes", "decided_at" }`.
   While `proposed` or `superseded`: comment, deltas, notes, decided_at are null (the athlete
   never sees the proposal). `applied`: final values + engine note. `modified`: the coach's
   values, `notes` null. `discarded`: deltas and notes null. `adjustment` is null while proposed.
   `delta_volume` is a fraction, `delta_kcal` percent points.
9. **Panel**: `/admin/panel/checkins` (inbox: pending first, then recently decided; nav item
   with pending count) and `/admin/panel/checkins/:id` (check-in summary, trends of the last
   check-ins + weight, engine proposal, decide form, comment). Links from the dashboard
   check-ins section and the client's file. Desktop first, responsive.
10. **App**: after sending, a coached athlete sees "your coach will review it" (no proposal);
    the check-in screen shows the latest check-in's review status, comment and applied change.

## Out of scope
Notifications (NUTRI-059), messages (NUTRI-060), API endpoints for the coach (panel only).

## Success criteria
- A coached client's check-in does not change their plan until the coach approves it.
- Solo athlete flow unchanged (regression specs).
- RSpec/Jest green, API contract + schema docs updated, i18n (es + en), manual + screenshots.
