# Check-in review in its own table; weekly adjustment as a calendar operation

**Date**: 2026-12-18

## Context
NUTRI-061: with a coach, the engine's weekly adjustment must wait for the coach
instead of being applied blindly. Values are PROVISIONAL (unattended run).

## Decision
- New additive table `checkin_reviews` (unique `checkin_id`, `coach_client_id`,
  status, engine proposal in the same units as `adjustments`, comment,
  `decided_by_id`, `calendar_operation_id`). An `adjustments` row exists only
  when the coach applies or modifies, so `adjustments` keeps meaning "applied
  change": hysteresis, `GET /adjustments` and the solo flow stay as they were.
- For clients the coach plans (`engine_plans = false`), applying changes the next
  7 days as one `CalendarOperation` of kind `adjustment` with a snapshot, so the
  existing undo works. With automatic plans, the engine regenerates the week.

## Alternatives considered
- A `status` on `adjustments`: every reader (hysteresis, API, solo flow) would have
  to filter "applied" rows, and a proposal without changes (comment only) has no
  adjustment to hang the status on.
- Apply by regenerating the plan for coached clients: would overwrite the coach's
  own planning.

## Consequences
- One more table and a join to read a check-in's outcome.
- Calendar undo restores values, not the review: the athlete still sees what the
  coach decided.
