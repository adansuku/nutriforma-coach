# Review: NUTRI-048

## Pre-review checks
`bash novaspec/guardrails/review-checks.sh NUTRI-048 master` → exit 0.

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

The declared-files check did not run: the script uses the gawk-only 3-argument
`match()`, and macOS ships BSD awk. There are no npm scripts at the repo root,
so lint and tests were skipped too. Checked by hand instead:
- Declared files: all present in the diff except `backend/app/models/block.rb`
  and `backend/app/models/coach_client.rb`, which did not need changes
  (tasks.md says the names are indicative).
- Calendar specs run in Docker: `spec/services/calendar`, `spec/domain/calendar`,
  `spec/requests/v1/{client_calendar,client_calendar_permissions,athlete_coach_plans}_spec.rb`,
  `spec/config/calendar_i18n_spec.rb`, `spec/models/calendar_operation_spec.rb`,
  `spec/migrations` → **305 examples, 0 failures**.

## Spec compliance
- [✓] Additive columns (`origin`, `source_block_id`, session/meal/exercise snapshot columns, `calendar_operation_id`) and the `calendar_operations` table. Both migrations are `change` with reversible `add_column`/`add_reference`/`create_table`.
- [✓] `Calendar::WeekGrid` is a pure PORO. It picks the covering window, else the grid anchored on the latest plan of this type, else of the other type, else the ISO Monday.
- [✓] Expansion and tiling: `Blocks::Schedule#leaves` adds nutrition leaves and `entries` (training) gives the same output as before. `until` is inclusive with a cut, `weekdays` filters entries, max span is 364.
- [✓] Replace and append: a `meal` block replaces only meals of the same type. Completed items are kept and reported (`Writer#remove`). Append writes after `next_position`.
- [✓] Dry-run runs inside a savepoint that is rolled back, and returns `conflicts`, `warnings`, `blocked` and `counts`. Allergens → 422 `allergen_conflict` (listed in `blocked` on a dry run). Diet and sport mismatches → warnings.
- [✓] Who: scope first (`current_user.organizations.find` + `policy_scope(organization.coach_clients)` → 404), then `ClientCalendarPolicy` (`view_clients` / `assign_plans` → 403). The assistant is read-only. A non-active link → 422 `client_not_active`. A block from another organization → 404.
- [✓] Operations log: `created`, full `removed` snapshot restored with original ids (`Snapshot.restore`, `insert_all!`, `record_timestamps: false`), `moved`, and `options`. Undo is a per-client stack. A row lock on the active `coach_clients` row serialises operations (the partial unique index guarantees one active link per client).
- [✗] **Reapply**: an `apply` that has already been reapplied still reports `reapplicable: true` and can be reapplied again, which duplicates the block's rows (see Blockers).
- [✓] Move: completed items → 422 `completed_item`. The move can change plan, and undo puts back the plan, day and position of every row that moved.
- [✓] Point edits are not operations and leave the block untouched. Exercises and recipes are limited to the organization's library. EditMeal checks allergens and diet.
- [✓] Engine draft: generators expose `#draft` without persisting, and `call` = `persist(draft)` (same behaviour). Unsupported sport → 422.
- [✓] Calendar read (`GET …/calendar`, max 92 days) and operations list. Athlete side: `current_first` order, new serializer fields, and private exercises and recipes from the user's own plan can be opened.
- [✓] i18n: every `Calendar::Error` code and report message is in es and en, and a source-scanning spec keeps the list honest.
- [✓] Docs: API contract §13, DB schema, vision, decision `calendar-operations-log-with-snapshot-undo.md` and `context/services/backend.md`.

## Conventions
- English code and comments, thin controllers, service objects plus pure POROs, consistent with the surrounding code. No stray prints or dead code found.
- Errors use the shared `Calendar::Error` → 422 `{ error, code, details }`, with messages from i18n.

## Decisions
- `pundit-scope-first-then-authorize`: followed (404 before 403) in all five controllers.
- `permission-matrix-single-poro`: followed. `ClientReach` was extracted from `CoachClientPolicy` and is reused, and the matrix is unchanged.
- `plan-calendar-in-backend-tz-header`: followed (`Time.zone.today` in the plan list and the calendar default range).
- `blocks-single-table-with-slots` / `nutrition-blocks-leaf-days-totals-on-read`: followed (snapshot copy, leaves by `meal_type`).
- `calendar-operations-log-with-snapshot-undo` (new): the implementation matches it. However, the decision's claim "el motor y el check-in leen igual que antes" does not hold for the regeneration job (blocker 2).
- `completion-events-table`: completions are respected for session and meal rows. See the suggestion about exercise-level completions.

## Risks
- Plan list order change: mitigated (engine-only users keep `week desc`). `checkins#prepare` and `ProcessCheckin#workouts_planned` were moved to `current_first`.
- The engine's weekly and in-place regeneration still treats `max(week)` and `checkin.week + 1` as "its" weeks, while coach plans now take `week` numbers as creation ordinals (blocker 2).
- Payload size is bounded by the API limits (364 days; 28 days × 12 targets). Copy targets are not bounded in distance from each other, so `DatedItems` can load a very wide range.

## Blockers
1. **A reapplied `apply` stays reapplicable, and reapplying it again duplicates the block on the calendar.**
   - Where: `backend/app/models/calendar_operation.rb:36-38` (`reapplicable?` = kind ∈ apply/reapply && !undone) and `backend/app/services/calendar/reapply_operation.rb:39,62`.
   - What happens: after `reapply(A)` creates R1, A's created rows are gone (R1 removed them), but A is still `reapplicable: true` in `GET …/calendar/operations`. A second `reapply(A)` finds none of A's rows to replace and adds the block's content again next to R1's rows.
   - Reproduced with a temporary spec (now deleted): apply a week (Mon and Thu) → reapply A → reapply A → **4 sessions** (Mon ×2, Thu ×2) instead of 2.
   - The future UI (NUTRI-053) will show a "reapply" action on A, because the API says it is reapplicable.
   - Fix: make an operation that has a not-undone `reapply` child non-reapplicable (and return that in the serializer), or resolve the reapply to the latest not-undone descendant in the `reapplied_from` chain. Add a regression spec.
2. **With `engine_plans: true`, the engine's in-place regeneration overwrites coach-written plans, and the wrong week.**
   - Where: `backend/app/services/calendar/plan_windows.rb:45` gives coach plans `week = max(week)+1`. `backend/app/jobs/regenerate_weekly_plans_job.rb:78,82` (`maximum(:week)` = "current week") and `:53` (`checkin.week + 1`) then pick one of those plans. `backend/app/services/generate_training_plan.rb:85` / `generate_nutrition_plan.rb:86` run `destroy_all` on its sessions and meals.
   - Reproduced with a temporary spec (now deleted): engine week 1 (2027-01-04) + a 2-week coach program (weeks 2 and 3), then `RegenerateWeeklyPlansJob.perform_now(client.id, reason: "profile_changed")`. The coach's sessions of 2027-01-18 (week 3, `origin: coach`) were replaced by engine sessions, and the real current week 1 was not regenerated.
   - A check-in whose `week + 1` matches a coach plan's ordinal does the same.
   - Coach work is lost: completed rows are destroyed too, and undo snapshots no longer match.
   - The proposal does not forbid calendar writes when `engine_plans` is on, and `checkins#prepare` was already fixed for this "weeks laid ahead" case (commit 4fc23d4), but the job was not.
   - Fix (pick one and record it): resolve the job's current and target week by date (`current_first`) and only destroy `origin: "engine"` rows; or never let the engine regenerate a `coach` plan; or refuse calendar writes while `engine_plans` is on. Add a regression spec.

## Suggestions
- `backend/app/services/calendar/revert.rb:39-43` and `writer.rb` (`completed?`) only treat `session`/`meal` completions as "completed". A session where the client has marked some exercises (kind `exercise`) but not the whole session is removed or deleted by replace or undo along with its `session_exercises`. Consider counting exercise completions as "has history" (keep and report).
- `backend/app/services/calendar/move_item.rb:75`: the same applies to moving a partly done session to another plan. Its exercise completions keep the old `plan_id`, so they stop showing on the moved row.
- `CopyRange`: also limit how far apart the `targets` can be (e.g. all within 364 days of `from`). Otherwise `DatedItems` loads, and `PlanWindows` may create plans across, an arbitrary range.
- `EditSession`, `EditMeal` and `DeleteItem` do not take the client lock. This is harmless today, but taking it would keep them serialised with a concurrent undo or reapply that snapshots the same rows.
- `novaspec/guardrails/review-checks.sh`: the `match(…, m)` call needs gawk. On macOS the declared-files check fails silently and the script still exits 0.

## Verdict
✗ Needs fixes: 2 blocker(s)

---

# Review round 2 (after fixes)

## Blockers
1. **Reapply chain** — fixed. `CalendarOperation#reapplicable?` is false while a
   not-undone `reapply` points at the operation (`has_many :reapplies`, preloaded
   in `GET …/operations` to avoid N+1). `ReapplyOperation` refuses it with
   `not_reapplicable`; undoing the reapply frees the original again.
   Regressions: `spec/models/calendar_operation_spec.rb`,
   `spec/requests/v1/client_calendar_review_regressions_spec.rb` (chain, flags,
   undo, query count).
2. **Engine vs coach plans** — fixed with two of the three proposed options
   (recorded as provisional in `vision.md`, the decision file and `AUTOPILOT.md`):
   - Generators raise `CoachPlanProtected` before touching a plan whose `origin`
     is not `engine`; `RegenerateWeeklyPlansJob` logs and skips it, and
     `POST …/generate` answers 409 `errors.coach_plan_protected`.
   - The job's "current week" is `current_first(Time.zone.today)` instead of
     `max(week)`.
   - With `engine_plans: true` every calendar write (operations and point edits,
     via `ClientLock#ensure_client!`) → 422 `engine_plans_enabled`; reads still work.
   Regressions: `spec/jobs/regenerate_weekly_plans_job_spec.rb` (the review's exact
   setup), `spec/requests/v1/coach_managed_plans_spec.rb`, the request spec above.

## Gates
- `rspec`: 2359 examples, 0 failures (line coverage 97.84%).
- `rubocop`: 528 files, no offenses. `brakeman -q`: 0 warnings.

## Suggestions left open (not blockers)
Exercise-level completions counted as "has history", a distance limit on
`CopyRange` targets, and the client lock in point edits. They stay as follow-ups.

## Verdict
✓ Approved
