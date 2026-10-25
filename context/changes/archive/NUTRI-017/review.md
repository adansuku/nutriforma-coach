# Review: NUTRI-017

## Pre-review checks

`bash novaspec/guardrails/review-checks.sh NUTRI-017 master` still exits **0**
while skipping the declared-files, lint and test checks (the known macOS false
pass, `context/gotchas/review-checks-false-pass-macos.md:3-20`):

```
✓ Diff is non-empty.
awk: syntax error at source line 5
ℹ︎ tasks.md has no 'Files to touch' section — skipping declared-files check.
ℹ︎ No lint script — skipping.
ℹ︎ No test script — skipping.
```

Verified by hand instead:

- All four declared files are modified plus the declared new files
  (`api/goals.ts`, `features/progress/labels.ts`, the two screen tests);
  backend untouched (`proposal.md:56`).
- `mobile/`: `npm run typecheck` exit 0, `npm run lint` exit 0, `npm test` →
  **30 suites / 147 tests** green (re-run for this review).
- Untracked `.agents/` (symlink) and `novaspec/skills/nova-spec/SKILL.md` are
  framework artifacts, not NUTRI-017: keep them out of the wrap commit.

## Round blockers re-check (closed)

1. **✓ B1 (keyboard) closed.** The sheet is now in normal flow: the modal
   container is `flex: 1, justifyContent: 'flex-end'` (`progress.tsx:330`), the
   backdrop stays absolute (`:260-266,322-329`), and the `ScrollView` sheet only
   sets `maxHeight: '85%'` + top radii (`:267-273,331-335`). With the sheet in
   flow, `KeyboardAvoidingView`'s iOS `padding` behavior now shrinks the content
   box and the sheet sits above the keyboard (`:256-259`). The scroll view also
   has `keyboardShouldPersistTaps="handled"`, `keyboardDismissMode="interactive"`,
   `automaticallyAdjustKeyboardInsets` and `accessibilityViewIsModal`
   (`:268-272`), so the save button receives taps with the keyboard open, the
   keyboard can be dragged away, and the background scroll is not announced.
   On Android the modal window still resizes itself
   (`ReactModalHostView.kt:332`), so no regression there. Residual: two inset
   mechanisms coexist and `maxHeight: 85%` is measured against the full KAV
   height — on a short screen with a tall keyboard the sheet can overflow above
   the modal top. Cosmetic, on-device check only.
2. **✓ B4 (time-bomb tests) closed.** The fixtures now derive their dates from
   today through a local `inDays()` helper (`progress-screen.test.tsx:26-31`):
   the happy-path goal is `inDays(42)` (`:37`) and the singular test uses
   `inDays(-10)` / `inDays(7)` (`:87-88`), matching the screen's local
   `isoDate(new Date())` filter (`progress.tsx:37-42,150-154`). The «Última
   medida: domingo 25 de octubre» assertion is driven by the fixed series date
   `2026-10-25` (`:20-21,76`), not by the clock. No wall-clock dependency is
   left in the suite.
3. **✓ B2 (hardcoded plan labels) remains closed.** `PLAN_KEYS` maps the
   subscription to typed i18n keys (`profile.tsx:10-14`), the chip resolves
   through `t()` with the raw enum only as fallback (`profile.tsx:55-58`), and
   the three labels live in `es.ts:67-69`; the visible copy is unchanged
   («Gratis», `profile.test.tsx:29`).
4. **✓ B3 (goal selection/countdown) remains closed.** `status === 'active' &&
   target_date >= today`, soonest wins (`progress.tsx:150-154`); the singular key
   is used for `weeks_available === 1` (`progress.tsx:215-220`, `es.ts:49-50`);
   the test covers one past plus one future goal and asserts the past one is not
   rendered (`progress-screen.test.tsx:84-96`).
5. **✓ Weight validation, reset and delta polish remain in place.**
   `Number.isFinite` + `> 0` + `<= 400` guard both in `submit` and in the button
   (`progress.tsx:102-105,292`); `openForm`/`closeForm` clear error and inputs
   (`:125-135`); positive deltas get `+` and the chip is hidden below 0.05
   (`:186-192`). Dead styles (`injuries.tsx` `h1`, Progress `goal`) are gone.

## Spec compliance

- [✓] **Range selector 4/8/12 really filters server-side.** `RANGES` / default
  12 at `mobile/src/app/(app)/progress.tsx:28,73`; `from` is computed and sent
  (`:85-97,90`); the backend filters check-ins and measurements
  (`backend/app/queries/progress_query.rb:10-12,24-27`), controller forwards
  `params[:from]` (`backend/app/controllers/v1/progress_controller.rb:7`). The
  chip state is honest.
- [✓] **Local ISO dates, no UTC off-by-one** (`progress.tsx:37-42`).
- [✓] **Weight figure, delta and last measurement.** Last two points
  (`progress.tsx:145-148`), metric + unit (`:180-184`), delta with explicit
  `+` for gains and a 0.05 dead band (`:186-192`), last-measure date
  (`:193-197`). `formatWeight` gives one decimal max with a comma
  (`mobile/src/features/checkin/format.ts:14-17`). Single point → no chip;
  flat series → no chip; nil weights never reach the series
  (`progress_query.rb:30-36`).
- [~] **Unsorted API points are trusted, not sorted.** Delta and
  `describeSeries` use `points[0]` / `points[length - 1]`
  (`progress.tsx:56-58,145-148`); correct only because `ProgressQuery` orders by
  date (`progress_query.rb:11-12`). The order is an implicit contract assumption.
- [✓] **Charts keep a textual alternative.** One `Card` per metric
  (`progress.tsx:233-252`) with `accessible` + `accessibilityRole="image"` and a
  label built from count, extremes and dates (`:51-67,242-244`); the SVG subtree
  is hidden on both platforms (`:246`). Empty series announces «sin datos
  todavía» (`:56`, `es.ts:45`).
- [~] **All four charts render even with no points.** The canvas lists the four
  cards (`docs/08-diseno/canvas.md:93`), so this looks intentional, but the
  proposal never states the change; the old test that asserted the opposite was
  removed.
- [✓] **Goal card, read-only, and filters expired goals.** Active + future
  target date, soonest wins (`progress.tsx:150-154`), `PhotoCard` with
  `imageUrl={null}` → brand monogram (no invented URL,
  `components/ui/photo-card.tsx:42-54`), event label
  (`features/progress/labels.ts:3-14`), date, API-provided weeks, singular copy
  for 1 (`:215-220`), engine message (`:222-224`). API client mirrors
  `GoalSerializer` (`api/goals.ts:5-24`).
- [✓] **No-goal invitation without a dead CTA** (`progress.tsx:227-231`,
  `es.ts:51-52`), per `proposal.md:35-36`; no «Objetivo» row in Profile
  (`proposal.md:37`); microbiota/compliance/streak absent (out of scope).
- [~] **Weight figure does not use the canvas token.** Canvas §7.2 names
  `metric` (`docs/08-diseno/canvas.md:92`), the theme exposes `Type.metric`
  (72 px condensed, `constants/theme.ts:84-85`); the code uses an ad-hoc
  `fontSize: 48, fontWeight: '700'` (`progress.tsx:318`).
- [~] **Profile groups replace the canvas' tertiary buttons**
  (`docs/08-diseno/canvas.md:105-106` vs `profile.tsx:33-46,62-86`), explicitly
  the proposal's scope (`proposal.md:24-25`) — justified, but canvas §8 is now
  stale.
- [✓] **Register-measurement sheet exists and reuses the same POST**, now with
  comma handling and client-side range validation (`progress.tsx:104-123`), and
  success reloads through `load()` (`:115-117`) so metric and charts update
  without a manual refresh (`proposal.md:61`).
- [~] **Failure behaviour implemented but still untested.** `setError` keeps the
  sheet open (`progress.tsx:118-120`), but the pre-existing failure test was
  removed and nothing replaced it; the suite only covers success
  (`progress-screen.test.tsx:110-123`). See Risks.
- [✓] `npm test`, `typecheck`, `lint` green (manual run above).

## Conventions

- **Goal fixtures are now clock-independent** (`progress-screen.test.tsx:26-31`),
  which is the right pattern for a screen that compares against "today"
  (`progress.tsx:150`). The fixed `2026-10-25` display assertions stay
  meaningful because they exercise the formatting path, not the filter.
- **Backend prose in the UI** — the goal card prints `goal.viability.message`
  verbatim (`progress.tsx:222-224`), which is `I18n.t(...)` output from the API
  (`backend/app/serializers/goal_serializer.rb:19`). This contradicts
  `docs/04-stack/i18n.md:15-17`, but the proposal explicitly asks for the
  engine's message (`proposal.md:22-23,40`): a spec/doc conflict that needs a
  decision or a local key derived from `viability.status`.
- Token drift remains: `borderRadius: 16` twice (`profile.tsx:94,99`) instead of
  `Radius.md` (`constants/theme.ts:99`); ad-hoc 48 px metric noted above.
- `profile.test.tsx` still lives under `features/progress/` and lacks the
  `-screen` suffix used by the other suites (`features/*/*-screen.test.tsx`).
- The new sheet content is not indented under its `ScrollView`
  (`progress.tsx:267-300`), and the KAV/ScrollView pair mixes two keyboard
  mechanisms (KAV padding + `automaticallyAdjustKeyboardInsets`); once the sheet
  is lifted by the KAV the auto-inset is redundant and should be dropped to
  avoid fighting insets on edge cases.
- Copy/keys are otherwise clean: `profile.plan.*` follows the namespacing rule,
  `goal.event.*` is declared in `tasks.md:12`, and all keys pass
  `i18n/index.test.ts:9`. No stray logs, no unused imports, no new lint
  suppressions (the `set-state-in-effect` disable at `progress.tsx:99` is
  pre-existing).
- `formatWeight` still comes from `features/checkin/format.ts` (`progress.tsx:21`)
  — harmless cross-feature import.

## Decisions

- [✓] `light-only-theme-mvp1`: both screens use `useColors()` tokens only.
- [✓] `lint-debt-fix-dont-silence`: no new `eslint-disable`.
- [✓] `injury-area-closed-selector`, `plan-day-computed-in-mobile`,
  `navigation-gate-fail-open`: untouched.
- No conflict with any live file in `context/decisions/` (archived excluded).
- The text-ownership conflicts above come from `docs/04-stack/i18n.md`, a stack
  doc rather than a decision; the API-prose case is explicitly backed by the
  proposal, so it is not an unjustified violation.

## Risks

- **The sheet layout is verified by reasoning, not on a device.** The in-flow
  structure is correct, but `maxHeight: '85%'` is relative to the full modal and
  can overflow above the modal on small screens with a tall keyboard; keep the
  `automaticallyAdjustKeyboardInsets`/KAV pair from double-insetting on iOS.
  Requires the on-device pass the tasks already mention.
- **The save-failure path lost its only test.** `proposal.md:48` and
  `tasks.md:21-22` call out «registrar medida» as the thing that can break; the
  removed test has no replacement. The happy path is covered
  (`progress-screen.test.tsx:110-123`).
- **Range race.** `load` has no request sequencing/abort
  (`progress.tsx:85-97`); tapping 4 → 12 quickly can let the slower 4-week
  response overwrite the 12-week one while the 12 chip stays selected.
- **Goals API failure looks like «no goal».** `listGoals().catch(() => [])`
  (`progress.tsx:91`) renders the invitation on a network error — the usual
  fail-open pattern, but an invented state for a success screen.
- **Empty state and metric use different sources.** The card is chosen from the
  unfiltered `measurements` list, the number from the range-filtered
  `series.weight` (`progress.tsx:145-148,172`). A user whose last measurement is
  older than 12 weeks sees «— kg» instead of the empty state or their last
  weight.
- **«Última medida» is really the last *weight* point.** Body-fat-only
  measurements (allowed by `api/measurements.ts:3-10`) do not update that date
  (`progress.tsx:146,195`).
- **Body-fat input is still unvalidated.** `Number(bodyFatPct.replace(',', '.'))`
  can be `NaN`/negative (`progress.tsx:113`); `Measurement` only validates
  `date` (`backend/app/models/measurement.rb:7`). The weight field is guarded;
  body fat is not.
- **Boundary delta is cosmetically wrong.** `Math.abs(delta) >= 0.05` passes for
  exactly `-0.05`, but `Math.round(-0.5)` yields `-0` and `formatWeight(-0.05)`
  becomes «0», so the chip reads «0 kg desde la última medida» on that exact
  boundary (`progress.tsx:186-190`, `format.ts:15-17`).
- **Expired goals now read as «no goal».** Filtering past dates is correct, but
  the only fallback is «Aún no tienes un objetivo con fecha» (`es.ts:51`), which
  is false for a user whose race has passed; consider a «objetivo finalizado»
  state later.
- **Top inset to confirm on device.** `paddingTop` went 60 → `Spacing.four` in
  Progress (`progress.tsx:312`) and Profile (`profile.tsx:93`), and to
  `ScreenHeader` in Injuries (`injuries.tsx:103`); the app has no top safe-area
  handling (`tab-bar.tsx:33-41` only handles the bottom; `plan.tsx:225` still
  keeps 60).
- **Remaining test gaps:** single point (no chip), flat series, cancel
  reopening with stale state, invalid weight, body-fat `NaN`, and
  `api/goals.ts` (no dedicated test, although `context/services/mobile.md:99`
  lists every `api/*` module as covered). The range test only asserts the
  `YYYY-MM-DD` shape (`progress-screen.test.tsx:98-107`): it would pass if the
  window ignored `range` and always sent today.

## Blockers

None.

## Suggestions

- Re-add the save-failure test (error visible, sheet still open, fields kept)
  and add single-point / flat-series / cancel / body-fat tests.
- Extract the goal selector as a pure `selectGoal(goals, today)` helper, as
  `hoy.ts` does, so the date filter is unit-testable without going through the
  screen.
- Add `api/goals.test.ts` and a test for `features/progress/labels.ts` (the
  uncatalogued-sport fallback).
- Fix the `-0.05` boundary with a rounding-aware check or by formatting the
  rounded delta before deciding to hide it.
- Validate body fat (`finite`, sensible range) before POST.
- Use the last measurement's date for «Última medida», not the last weight
  point's.
- Guard `load()` against out-of-order responses so the chip and the data cannot
  disagree.
- Drop `automaticallyAdjustKeyboardInsets` now that the KAV lifts the sheet;
  keep one mechanism and confirm the small-screen overflow on a device.
- Move the profile test to `features/profile/profile-screen.test.tsx`; use
  `Radius.md` in Profile (`profile.tsx:94,99`) and `Type.metric` for the weight
  figure (`progress.tsx:318`).
- After a successful save, refetch measurements/progress only (the goal list
  cannot change), and consider showing the last weight instead of «—» when the
  selected window has no points.
- Record the `viability.message` ownership conflict (API prose vs
  `docs/04-stack/i18n.md:15-17`) as a decision or move the copy behind
  `goal.viability.*`.

## Verdict

✓ Ready for /nova-wrap
