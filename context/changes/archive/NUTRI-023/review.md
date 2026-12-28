# Review: NUTRI-023

Diff reviewed: `git diff origin/master...HEAD` (5 commits, 66 files) + working tree (clean).

## Pre-review checks

`bash novaspec/guardrails/review-checks.sh NUTRI-023 origin/master` → exit 0, but
two of its four checks did not actually run, for environment reasons:

```
✓ Diff is non-empty.
awk: syntax error at source line 5
 context is
	      if (match($0, >>>  /[`"]?([\.a-zA-Z0-9_\/-]+\.[a-zA-Z0-9]+)[`"]?/, <<<
awk: illegal statement at source line 5
ℹ︎ tasks.md has no 'Files to touch' section — skipping declared-files check.
ℹ︎ No lint script — skipping.
ℹ︎ No test script — skipping.
```

- Declared-files check: the script uses gawk's 3-argument `match(..., m)`;
  macOS ships BSD awk, so the section is parsed as empty and the check is
  skipped (false "no Files to touch section"). Checked by hand: every declared
  path is in the diff except `backend/app/controllers/v1/{training_plans,nutrition_plans}_controller.rb`,
  which did not need changes (the serializers carry the calendar fields) —
  acceptable.
- Lint/test: there is no `package.json` at the repo root (monorepo), so both
  are skipped. Real gates run instead:
  - Backend `bin/dev exec -T web bash -c "RAILS_ENV=test bundle exec rspec"` →
    **1253 examples, 0 failures**, line coverage 95.63 %.
  - Backend `bundle exec rubocop` → **362 files, no offenses**.
  - Mobile `npm run test:ci` → **43 suites / 285 tests passed**;
    `npm run lint` → clean; `npx tsc --noEmit` → clean.

## Spec compliance
- [✓] `Rules::PlanCalendar` pure PORO (`date_for`, `ends_on`, `today_day`, `period`, `days`, `training_days`) with no `% 7` wrap; spec with fixed dates.
- [✓] `X-Time-Zone` applied with `Time.use_zone` around every `V1` action; unknown/empty/missing → `Madrid`, never an error (request specs: Foo/Bar, empty, path-like, no leak after the request, 401 still 401).
- [✓] Training detail: `ends_on`, `today_day`, `period`, `days[7]` with explicit `rest`/`session_id`, `sessions[].date`. Lists add `ends_on` with no extra query.
- [✓] Nutrition detail: calendar fields, `meals[].date` + `time`, ordered by day then time (type/id as stable tie-break); preloads recipes (was N+1 before).
- [✓] `profiles.meal_times` jsonb, additive/reversible migration, overrides only; `Meal::DEFAULT_TIMES` marked PROVISIONAL; `ProfileSerializer` returns the full schedule; partial merge + `null` resets to default; unknown key / bad time → localized 422.
- [✓] `PUT /profiles` regenerates only when a generation field changed (`UpdateProfile`), not for `meal_times` nor for a no-op update; specs cover both and the rejected-update case.
- [✓] Generators use `Time.zone.today` for `starts_on`.
- [✓] Mobile: client sends `X-Time-Zone`; `planDayIndex` removed; Hoy uses `today_day`/`period`/`days`; explicit rest; finished → check-in card, upcoming → "Tu plan empieza el …"; "Desayuno · 8:00".
- [~] Selector in Comida del día: 7 pills labelled with the weekday initial of each `date`, switches meals/intake. **But the "default `today_day`" only holds on the first visit** — see Blockers.
- [✓] "Horario de comidas" screen from Perfil, client-side HH:MM normalisation, 422 message surfaced.
- [✓] Docs: API contract, DB schema, manual (cliente/hoy, cliente/perfil) with regenerated screenshots and `screens.json`; new decision written and the superseded one archived.
- [~] Unscoped change: `meal.snack` relabelled `Tentempié` → `Merienda` globally (`mobile/src/i18n/es.ts:305`). Coherent with the 17:30 default and the manual, but not in the proposal and it changes the label on every screen that shows a snack.

## Conventions
- Code/comments in English, docs in Spanish, i18n for every new user-facing string (backend `es.yml`, mobile `es.ts`). No stray prints or dead code found.
- `mobile/src/app/(app)/meal-times.tsx:47` adds another `// eslint-disable-next-line react-hooks/set-state-in-effect`. There is precedent (6 others in `mobile/src`) and `lint-debt-fix-dont-silence.md` literally covers pre-existing debt, so not a blocker; but the rule fires only because `load()` does a synchronous `setLoadError(false)` — using `useFocusEffect` (as `plan.tsx` does) would both avoid the disable and fix the stale-data issue below.
- `mobile/src/app/(app)/plan.tsx:39` builds the spoken label with a hardcoded `", "` separator instead of an i18n template. Minor nit.

## Decisions
- `plan-calendar-in-backend-tz-header.md` (new): respected — single place for the calendar, header-based zone, fallback, no wrap.
- `plan-day-computed-in-mobile.md`: correctly moved to `archived/` with "Superseded" note; no client day computation left.
- `pundit-scope-first-then-authorize.md`: plan controllers unchanged; `ProfilesController#update` still authorizes before `UpdateProfile`.
- `first-sidekiq-job.md` / NUTRI-021 regeneration: the job and its "regenerate in place, keep `starts_on`" semantics are kept.
- No unjustified conflicts.

## Risks
- **Docs/decision state a fact that is false about jobs.** The decision (`context/decisions/plan-calendar-in-backend-tz-header.md:37`), the API contract (`docs/03-api/contrato-api.md:20`), `docs/02-datos/esquema-bd.md` (starts_on row) and the generator comments (`backend/app/services/generate_nutrition_plan.rb:71`, `generate_training_plan.rb:76`) say jobs always use the app zone. ActiveJob 8.1 serializes `Time.zone.name` at enqueue and runs `perform` inside `Time.use_zone(timezone)` (`activejob-8.1.4.1/lib/active_job/execution_state.rb:7`). So `RegenerateWeeklyPlansJob` enqueued from `POST /checkins` (and from `PUT /profiles`, injuries) runs in the **device's** zone and the next plan's `starts_on` follows `X-Time-Zone`. The behaviour is actually the desirable one (e.g. a Canary Islands user checking in at 23:30 does not get a plan that starts "tomorrow"/`upcoming`), but it is undocumented, untested, and the written statement will mislead whoever touches it next.
- Finished-week card ignores whether the check-in was already done (`mobile/src/app/(app)/plan.tsx`, `overview.period === 'finished'` branch): right after submitting a check-in (regeneration is async in Sidekiq) or for a coach-managed client (the job returns early, the coach has to publish), Hoy keeps saying "Tu semana ha terminado, haz el check-in". Product-level edge, not in the spec; worth a follow-up.
- `generation_fields_changed?` relies on AR dirty tracking: a `PUT /profiles` that resends identical values no longer regenerates (it did before NUTRI-023). Intended and documented in the contract; noting it as a behaviour change of NUTRI-021.
- `ActiveSupport::TimeZone[header]` with arbitrary client input: invalid identifiers raise inside `create` before the `||=` assignment, so the global zone cache does not grow with garbage headers. OK.
- CORS: `headers: :any` already allows the new custom header for Expo web. OK.

## Blockers
1. **Comida del día does not reopen on today's day.** `mobile/src/app/(app)/nutrition/[id].tsx:53` keeps `pickedDay` in component state and only resets it on unmount; line 63 prefers it over `defaultDay(plan)`. `nutrition/[id]` is a route of the `(app)` `Tabs` navigator, whose screens stay mounted after the first visit (the comment at `plan.tsx` "Refetch whenever the screen regains focus … without remounting" relies on exactly that). Scenario: open Comida del día, tap day 6, go back to Hoy, tap "Calorías de hoy" → the detail opens on day 6, not today, and its kcal header no longer matches Hoy; same across midnight or after a new plan is generated (a stale pick can also point to a day of a different plan id). The spec says the selector defaults to `today_day` (M3); the unit test only covers a fresh mount. Fix: reset `pickedDay` (and reload) on focus / when `id` changes, e.g. `useFocusEffect(useCallback(() => { setPickedDay(null); load(); }, [load]))`, plus a test that re-focuses the screen.

## Suggestions
- Fix the "jobs use the app zone" wording in the decision, contract, schema doc and generator comments to "jobs inherit the zone of the request that enqueued them (ActiveJob); cron/console jobs use the app zone", and add a job spec asserting the check-in path keeps the zone.
- `mobile/src/app/(app)/meal-times.tsx:23` claims Comida del día refetches on focus; it does not (`nutrition/[id].tsx:61` loads only when `id` changes), so after saving a new schedule an already-mounted Comida del día shows the old order/times. The `useFocusEffect` fix for the blocker also fixes this.
- `updateMealTimes` always sends the four slots (`validateMealTimes` returns all of them), so any save freezes the current defaults as overrides and future changes to `Meal::DEFAULT_TIMES` (still PROVISIONAL, pending the expert) will not reach those users. Consider sending only slots that differ from the loaded values, or not storing overrides equal to the default in `Profile#merge_meal_times`.
- A `meal_times` value of `""` yields the 422 message "… (revisa: )" with an empty value; minor wording polish.
- Mention the `Tentempié` → `Merienda` relabel in the PR description (it is visible beyond this feature).
- Fix `novaspec/guardrails/review-checks.sh` for BSD awk (or document gawk as a requirement) so the declared-files check really runs on macOS.

## Verdict
✗ Needs fixes: 1 blocker

## Re-review (after fixes)
- Blocker fixed: `nutrition/[id].tsx` now uses `useFocusEffect` to clear the picked day and refetch on every focus; new test "reopens on today and refetches the plan when the screen regains focus".
- `meal-times.tsx` loads on focus (the new `eslint-disable` is gone); only changed slots are sent (`changedMealTimes`), so saving no longer freezes the provisional defaults.
- `plan.tsx` label join moved to i18n (`hoy.stepLabel`).
- Job time zone: docs, decision and generator comments now say jobs inherit the enqueuing request's zone (ActiveJob), pinned by a spec in `profiles_spec.rb`.
- Not addressed (out of scope, noted in AUTOPILOT / follow-up): finished-week card while regeneration runs; `""` value wording in the 422.
- Gates: backend RSpec 1254/0, RuboCop and Brakeman clean; mobile typecheck, lint, Jest 292/292 green.

## Verdict (re-review)
✓ Ready for /nova-wrap
