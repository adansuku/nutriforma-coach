# Review: NUTRI-021

## Verdict
✓ Ready for /nova-wrap

## Pre-review checks
`bash novaspec/guardrails/review-checks.sh NUTRI-021 master` output:

```
✓ Diff is non-empty.
awk: syntax error at source line 5
 context is
	      if (match($0, >>>  /[`"]?([\.a-zA-Z0-9_\/-]+\.[a-zA-Z0-9]+)[`"]?/, <<<
awk: illegal statement at source line 5
awk: illegal statement at source line 5
ℹ︎ tasks.md has no 'Files to touch' section — skipping declared-files check.
ℹ︎ No lint script — skipping.
ℹ︎ No test script — skipping.
```

The awk error is in the script's own declared-files extraction (3-arg `match()`,
a GNU-awk-only form — this machine's `awk` doesn't support it) — a script bug,
not a finding about the diff. The diff-non-empty check passed and the script
exited gracefully past it. Not a blocker; tasks.md does have a "Files to
touch" section in prose form, just not matching the script's expected
heading, so that check was skipped rather than failed.

## Spec compliance
All closed decisions and success criteria verified against the actual diff:

- **Incremental kcal model**: `Rules::CalorieCalculator#target_with_delta`
  (`backend/app/domain/rules/calorie_calculator.rb:40-46`) is a new public,
  pure method: `raw = previous_kcal * (1 + delta_kcal_pct)`, clamped by the
  same `min_calories` floor as `#target`. `GenerateNutritionPlan#macro_targets`
  (`backend/app/services/generate_nutrition_plan.rb:34-38`) calls it only when
  `previous_plan` exists, else falls back to `#target` (first-week case) —
  matches the closed decision exactly.
- **Volume delta**: `Rules::TrainingPlanBuilder#initialize` gained
  `volume_delta_pct: 0.0` and `#scaled_sets` clamps
  `(max * (1 + delta)).round` to `[min, max]` of the level template
  (`backend/app/domain/rules/training_plan_builder.rb:17,76-81`). Only `sets`
  is touched; session/exercise counts are untouched. Verified against 3 new
  unit examples (`training_plan_builder_spec.rb`) covering no-delta,
  negative-clamped, positive-clamped.
- **Async job after commit**: `ProcessCheckin#call`
  (`backend/app/services/process_checkin.rb:12-27`) — the
  `RegenerateWeeklyPlansJob.perform_later(@user.id)` call is textually
  outside the `ActiveRecord::Base.transaction do...end` block (line 24, after
  the block closes at line 18). `ApplicationJob`
  (`backend/app/jobs/application_job.rb`) confirmed untouched since the
  initial scaffold commit (`18fae5a`) — this is indeed the first real job.
- **Idempotency**: both `GenerateNutritionPlan#persist` and
  `GenerateTrainingPlan#persist` now use `find_or_initialize_by(week:)`
  instead of `create!` (`generate_nutrition_plan.rb:54-69`,
  `generate_training_plan.rb:50-68`), with children (`meals`/`sessions`)
  destroyed and recreated on every persist — correct for idempotent
  re-generation. `RegenerateWeeklyPlansJob#regenerate_next_week`
  (`backend/app/jobs/regenerate_weekly_plans_job.rb:42-49`) derives
  `target_week` from `checkin.week + 1` (the triggering checkin's own stable
  `week` column), **not** from `plans.maximum(:week) + 1` — confirms the
  documented mid-build fix is present in the final code, not the buggy first
  draft. Verified by the job spec's explicit "is idempotent: running it twice
  … does not duplicate the week" example running `perform_now` twice.
- **Three trigger reasons**: `"checkin"` (default), `"injury_changed"`,
  `"profile_changed"` all present and dispatched via `case reason` in
  `RegenerateWeeklyPlansJob#perform` (lines 29-38).
  `InjuriesController#create`/`#destroy` call `enqueue_regeneration`, gated
  on `current_user.training_plans.exists?`
  (`backend/app/controllers/v1/injuries_controller.rb:17,25,38-42`).
  `ProfilesController#update` (not `create`) calls the job gated on
  `has_plans?` (`backend/app/controllers/v1/profiles_controller.rb:29,39-41`).
  Both match the spec exactly.
- **Acceptance criteria via real endpoints**:
  `spec/requests/v1/checkins_regeneration_spec.rb` exercises `POST
  /v1/checkins` through `perform_enqueued_jobs`, and asserts the real
  `+delta_kcal%` relationship against `next_plan.target_kcal` pulled from the
  DB — not a service-unit check. The same file's second example exercises
  `POST /v1/profiles/injuries` and verifies excluded leg exercises in the
  real persisted plan. Both criteria are genuinely end-to-end.
- **Mobile claim verified**: `nutrition_plans_controller.rb:12` and
  `training_plans_controller.rb:12` both use
  `current_user.<plans>.order(week: :desc)`, confirming `list[0]` is already
  the most recent week — the "no mobile changes needed" claim holds.
- **Test queue adapter**: `config/environments/test.rb` now sets
  `config.active_job.queue_adapter = :test` (previously inherited `:sidekiq`
  from `config/application.rb`), and `spec/rails_helper.rb` adds `config.include
  ActiveJob::TestHelper`. Both confirmed present and correctly commented.

## Conventions
- `target_with_delta` lives on `Rules::CalorieCalculator`, pure Ruby, no
  Rails dependency — consistent with the rest of `Rules::`.
- `RegenerateWeeklyPlansJob` is a conventional `ApplicationJob` subclass with
  `queue_as :default` and a single `perform` entry point; private helper
  methods follow the existing service-object style used elsewhere in the
  codebase.
- No dead code, no debug statements (`puts`/`binding.pry`/commented-out
  code) found in the diff. No stray `TODO`/`FIXME`.
- Comments throughout the diff are in English, consistent with
  `CLAUDE.md`'s "code and comments always in English" rule, even though they
  reference Spanish-documented decisions by file path — correct per
  convention (identifiers/code in English, narrative docs in Spanish).

## Decisions
- **No contradiction of `taper-volume-cap-over-standalone-rule.md`**: the
  job and generators only consume the already-persisted, already-capped
  `adjustment.delta_volume` — `RegenerateWeeklyPlansJob#delta_volume_pct`
  (line 76-78) reads the stored value directly with no re-derivation or
  second-guessing of the cap. `AdjustmentEngine#cap` remains the single
  place where the taper cap is applied, untouched by this ticket.
- **`injury-area-closed-selector.md` / R11 respected**: rule logic in
  `Rules::InjuryZoneMap` is unchanged; this ticket only changes *when*
  regeneration is triggered (immediately on injury create/destroy, via the
  controller), not the zone-exclusion logic itself.
  `GenerateTrainingPlan#excluded_muscle_groups` is unchanged and still reads
  `profile.injuries.pluck(:area)` directly from the DB at generation time.
- **Two new architectural decisions not yet written**
  (`context/decisions/incremental-weekly-adjustment.md`,
  `context/decisions/first-sidekiq-job.md`) — confirmed absent from `ls
  context/decisions/`. Per the brief, this is expected at this stage (written
  during `/nova-wrap`, not during build) — **flagged as a wrap reminder, not
  a blocker**. Note: `docs/05-reglas/motor-reglas.md`'s new subsection
  already references `context/decisions/incremental-weekly-adjustment.md` by
  path before it exists — harmless forward reference, becomes valid once
  wrap creates the file, but worth creating it in the same wrap pass so the
  docs link doesn't dangle.
- **Mid-build job-design pivot**: confirmed the final code reflects the
  fixed version. `regenerate_next_week` uses `checkin.week + 1` (line 44),
  not `plans.maximum(:week) + 1`. The job's own docstring (lines 9-12) and
  `tasks.md` task 5's note both document the same fix consistently.

## Risks
- **Full test suite**: `307 examples, 0 failures` (matches expected count
  exactly), 91.83% line coverage, run via `./bin/dev exec web bash -c
  "DISABLE_BOOTSNAP=1 RAILS_ENV=test bundle exec rspec"`.
- **RuboCop**: `86 files inspected, no offenses detected` over all touched
  paths (`app/jobs app/services app/domain app/controllers/v1
  config/environments/test.rb spec/jobs spec/services spec/domain
  spec/requests/v1 spec/rails_helper.rb`).
- **Brakeman**: 1 warning, pre-existing (`EOLRails` — Rails 8.0.5.1 support
  ended 2026-10-07, unrelated to this diff, same as before this ticket). No
  new findings.
- **N+1 / performance**: `RegenerateWeeklyPlansJob` issues simple, scoped
  queries per call (`user.checkins.order(week: :desc).first`,
  `user.training_plans.maximum(:week)`) — no N+1 pattern observed. The
  controllers' enqueue calls (`current_user.training_plans.exists?`,
  `has_plans?`) are each a single lightweight `EXISTS` query.
- **No-op update still enqueues a job**: confirmed —
  `ProfilesController#update` enqueues `RegenerateWeeklyPlansJob` whenever
  `has_plans?` is true, regardless of whether `profile_params` actually
  changed any value (e.g. resubmitting identical data triggers a full
  regeneration). This is explicitly called out and accepted in
  `proposal.md`'s own Risks section ("si el perfil cambia varias veces
  rápido, se encolan varios jobs — mitigado por la idempotencia... el
  último job en correr gana") — not a blocker, but worth keeping in mind if
  job volume becomes a concern later (e.g. the mobile profile screen
  autosaving on every field blur).

## Blockers
none
