# First real Sidekiq job: async regeneration, week derived from the checkin

**Date**: 2026-10-25

## Decision
`RegenerateWeeklyPlansJob` (NUTRI-021) runs async via `ActiveJob`/Sidekiq —
the first real job in the project (until now only the bare `ApplicationJob`
scaffold existed). Its target week for a check-in trigger is derived from
`checkin.week + 1` (a stable value from the triggering record), never from
`plans.maximum(:week) + 1` computed at perform time.

## Discarded alternative
Synchronous execution inside `POST /checkins`'s request-response cycle —
discarded because `docs/03-api/contrato-api.md` already anticipated an
async job for this before this ticket existed, and plan generation (walks
the catalog, builds sessions/meals) isn't instant.

A first draft of the job itself computed the target week dynamically
(`plans.maximum(:week) + 1`) inside `perform` — discarded once the job's own
idempotency test caught it: a Sidekiq retry after a successful first run
would advance to week+2 instead of repeating week+1, defeating the point of
`find_or_initialize_by(week:)` in the generators.

## Why
Async matches the documented contract and avoids blocking the check-in
response on catalog-walking work. Deriving the target week from the
triggering checkin's own `week` column (not from mutable plan state) makes
retries genuinely idempotent — the same event always targets the same week
regardless of how many times it's retried.

## Accepted cost
Test infrastructure had to be added that didn't exist before:
`config.active_job.queue_adapter = :test` in `config/environments/test.rb`
(previously inherited `:sidekiq` from `config/application.rb` in every
environment) and `ActiveJob::TestHelper` in `spec/rails_helper.rb`.

> NUTRI-039 added bounded retries (`BoundedRetries`, 5 attempts, Sentry on give-up) and `checkin_id:` as the job argument, so a late retry keeps its week.
