# Review: NUTRI-016

## Pre-review checks

`bash novaspec/guardrails/review-checks.sh NUTRI-016 master` exits **0** again
while skipping everything (BSD awk has no 3-arg `match()`, no root
`package.json`): same false pass recorded in
`context/gotchas/review-checks-false-pass-macos.md`. Output unchanged:

```
✓ Diff is non-empty.
awk: syntax error at source line 5
ℹ︎ tasks.md has no 'Files to touch' section — skipping declared-files check.
ℹ︎ No lint script — skipping.
ℹ︎ No test script — skipping.
```

Verified by hand instead:

- `git status --short`: the four declared files modified (`tasks.md:9-12`) plus
  one new test file, `mobile/src/features/checkin/format.test.ts`; backend
  untouched, as scoped. Framework artifacts (`.agents/`,
  `novaspec/skills/nova-spec/`, `context/changes/active/NUTRI-016/`) stay out.
- `mobile/`: `npx tsc --noEmit` exit 0, `npm run lint` exit 0,
  `npm test` → **29 suites / 144 tests** green (11 in
  `checkin-form.test.tsx`, 1 in `format.test.ts`).

## Round-1 blockers re-check

1. **✓ Weight dead end closed.** Rendering and continuation now share one
   predicate, `weightValid` (finite + 30-300, `checkin.tsx:116-117`), used by
   `canContinue` (`:124`) and by the render (`:206`): while the value is missing,
   invalid or out of range the `Field` stays mounted, so every keystroke lands;
   the stepper only appears for an accepted value. Out-of-range input gets an
   explicit reason (`checkin.tsx:237-239`, copy `i18n/es.ts:40`) instead of a
   silently disabled button, and `adjustWeight` is now only reachable from a
   valid base (`:131-135`). Covered by the new test with `prepare.weight: null`
   that types «7» (field and hint stay) and then «78» (`checkin-form.test.tsx:
   137-149`) — the exact path that had no coverage before.
2. **✓ Skip no longer leaks digestive answers.** `submit` takes an optional
   override merged into a snapshot of the form (`checkin.tsx:137-139`), and
   «Saltar este paso» passes empty digest fields (`:331`), so the serialisation
   guards at `:150-151` omit both. The new test selects «Intensa», skips, and
   asserts `digest_bloating`/`digest_transit` are `undefined` and the clinical
   disclaimer is absent from the result (`checkin-form.test.tsx:151-166`), which
   matches the documented edge (`proposal.md:51`). The double-submit guard
   (`checkin.tsx:138`) also landed, closing the earlier risk.

No regressions observed in the re-read of the whole screen: the step machine,
the digest counter decision, both clinical call sites, the result math and the
neutral branch are unchanged; the form disclaimer still comes from the live form
and the result one from the persisted check-in + rule.

## Spec compliance

- [✓] **≤ 6 mandatory screens, keyboard only for weight without a reference**
  (`proposal.md:56`): six-step machine (`checkin.tsx:52-63`, `StepBar` at
  `:188`), keyboard only on step 1, and only while the value is not yet valid.
- [✓] **One question per screen, digest block optional and outside the counter**
  (`checkin.tsx:54-63,186-202`): the digest screen is labelled «Paso opcional»
  and does not pretend to be step 7.
- [✓] **«Siguiente» blocked until answered** for steps 2-6
  (`checkin.tsx:120-128,337-341`); on the digest step «Enviar» is disabled until
  something is answered and «Saltar» always submits nothing
  (`:318-333`). Tested at `checkin-form.test.tsx:59-63,116-135`.
- [✓] **«Atrás» preserves answers** for scales, weight, workouts and digest
  (single `form`, `checkin.tsx:114,344-351`); test at
  `checkin-form.test.tsx:99-114`.
- [✓] **Six documented questions, RPE/performance/injury removed.** Closed
  decision (`proposal.md:35-40`); the injury path is not lost because R11 reads
  `Injury` records server-side, not the check-in
  (`backend/app/services/process_checkin.rb:56-72`).
- [✓] **`workouts_done` is asked correctly.** It is the only contract field the
  backend cannot derive (`mobile/src/api/checkins.ts:22-27`); chips
  `0..max(planned+2, 7)` (`checkin.tsx:117-118,271-281`) include «no trainings»
  and send `0` thanks to the `!== ''` guard (`:149`), fixing the old truthiness
  bug. Same for `digest_bloating: 0` (`:150`), so «Nada» reaches R10 and does
  not fire it.
- [✓] **Digest ranges match the docs.** Bloating 0-3, transit 1-7 Bristol
  (`scale-labels.ts:17-37`), mirroring
  `docs/06-microbiota/enfoque-microbiota.md:45-56`.
- [✓] **Clinical red lines, both directions.** Form call site uses the live form
  (`checkin.tsx:177-180,310-312`); the result uses the persisted check-in plus
  the governing rule (`:373-377,421-423`); both go through the pure helper, as
  `clinical-logic-single-source-of-truth` requires. Tests: form
  (`checkin-form.test.tsx:169-177`), historical summary with high bloating under
  a non-R10 rule (`:232-251`), negative case (`:252-270`), and the new
  skip-does-not-warn case (`:151-166`). Disclaimer text is byte-identical to
  `docs/06-microbiota/enfoque-microbiota.md:63-73`.
- [✓] **Edge «digest step skipped → no digestive signals»** (`proposal.md:51`)
  now holds for both a blank and a partially answered step.
- [✓] **Result contract.** «Tu próxima semana» + week/done, notes, kcal
  `antes → después` from `target_kcal` and `delta_kcal` (`checkin.tsx:367-371,
  394-402`), volume as a percentage (`:404-411`), neutral green message when
  there is no adjustment (`:414-419`), disclaimer after the card. Math matches
  the contract: `delta_kcal` is a percent, `delta_volume` a fraction
  (`mobile/src/api/checkins.ts:31-34`, `process_checkin.rb:101-106`).
- [~] **Result «dos bloques antes → después (kcal y volumen)»**
  (`docs/08-diseno/canvas.md:80-81`): kcal uses the arrow, volume is a signed
  percentage only. Covered by the closed decision (`proposal.md:43-45`) — no
  volume baseline exists — so accepted.
- [~] **Failure: message shown, form not lost** (`proposal.md:53`) — implemented
  (`checkin.tsx:137-158,316`) but still untested.
- [✓] **Copy via `t()`** for every new string (`i18n/es.ts:26-57`); only the
  pre-existing, docs-fixed disclaimer stays inline (`checkin.tsx:27-32`).
- [✓] **No backend change**, as scoped (`proposal.md:61-63`).

## Conventions

- Style is consistent with the screen/feature conventions (theme tokens, one
  local `StyleSheet`, shared `Button`/`Chip`/`ScaleOption`/`StepBar`/
  `ScreenHeader`). No unused imports (`Brand` is still used by the spinner at
  `checkin.tsx:165`), no prints; lint and typecheck clean.
- `WEIGHT_MIN`/`WEIGHT_MAX` are still duplicated between `weightValid`
  (`checkin.tsx:117`) and `adjustWeight` (`:133`) and echoed in the copy
  (`i18n/es.ts:40`); a named pair would keep the three in sync.
- `checkin.tsx:323` passes `submit` straight to `Button`, whose prop type is
  `() => void` while `Pressable` forwards the press event: the event becomes the
  `override` argument and is spread into `data` (`:139`). Harmless today because
  only known keys are read, but `onPress={() => submit()}` removes the trap.
- Dead/duplicated bits from round 1 remain: `'digest'` in `StepKey`
  (`checkin.tsx:36`), `TOTAL_STEPS` duplicating `STEPS.length` (`:68` vs `:63`),
  the repeated `scaleKey(current!.key)` with non-null assertions (`:256-259`),
  and the magic `Math.max(planned + 2, 7)` chip count (`:118`).
- `formatWeight` is correct for the values in play (`format.ts:15-17`);
  `.replace(',0', '')` is a string trick that `Number.isInteger` would express
  more safely. Now has a unit test (`format.test.ts:1-10`).
- `format.test.ts` is a new file not declared in `tasks.md:14-15` («New files:
  Ninguno»). The guardrail only checks declared → diff, so nothing fails, but
  the artifact should list it before wrap.
- Untracked `.agents/` (symlink to `novaspec/skills`) and
  `novaspec/skills/nova-spec/SKILL.md` are framework files, not NUTRI-016; keep
  them out of the wrap commit (same as NUTRI-014).

## Decisions

- [✓] `clinical-logic-single-source-of-truth`: the disclaimer is never
  re-derived inline; each call site passes its own data source to
  `needsClinicalDisclaimer` (`checkin.tsx:177-180,373-377`).
- [✓] `light-only-theme-mvp1`: only `useColors()` tokens (`c.greenText`,
  `c.danger`, `c.track`, `c.border` exist in both maps,
  `constants/theme.ts:12-52`); the `Brand.green` spinner is the pre-existing
  exception the theme file allows.
- [✓] `lint-debt-fix-dont-silence`: the `eslint-disable` at `checkin.tsx:111`
  is pre-existing and unchanged.
- [!] **R8 stays unreachable from the client** (needs `rpe`/`performance`,
  `backend/app/domain/rules/checkin_rules/rule_r8.rb:8-11`, and no screen writes
  them). Documented as debt in `proposal.md:35-38`, so not a violation of
  `taper-volume-cap-over-standalone-rule` (still true at engine level), but the
  decision's premise no longer holds end-to-end. It deserves its own memory
  entry so it is not rediscovered as a bug.
- [✓] No other live decision is contradicted (`context/decisions/*.md`,
  `archived/` excluded).

## Risks

- **Typing past the first valid value loses the rest.** The field switches to
  the stepper the moment the value becomes valid (`checkin.tsx:206`), so a third
  keystroke in the same number («780», «78,4») is dropped after «78». The stepper
  still reaches any value, so this is a data-quality nit, not a dead end;
  switching on blur (or an «editar a mano» toggle) would remove it.
- **The range hint fires while typing** (`checkin.tsx:237-239`): «7» already
  shows the red «entre 30 y 300 kg». Correct, slightly eager; a neutral tone
  until blur would read better.
- **The «already checked in» summary branch looks unreachable against the real
  API.** `prepare.week` is `max(week) + 1`
  (`backend/app/controllers/v1/checkins_controller.rb:21`), so
  `checkins.find(ck => ck.week === prep.week)` (`checkin.tsx:98,170`) cannot
  match after a check-in; the test at `checkin-form.test.tsx:203-222` mocks a
  payload the backend cannot produce. Consequence: `tasks.md:5-6` («resultado al
  volver con el check-in ya hecho») does not happen in production — revisiting
  the tab shows the next week's form. Pre-existing logic kept by this diff, so
  not a blocker here.
- **`antes → después` depends on plan freshness.** `latestNutritionPlan()` is
  read once at mount (`checkin.tsx:93`). Today `POST /checkins` only stores the
  adjustment (`process_checkin.rb:101-106`), so the baseline is right; if a later
  ticket applies the adjustment to the plan, «antes» would silently become
  «después» and the pair would double-count.
- **`target_kcal: 0`, or an adjustment with no notes and no non-zero delta,
  renders «0 → 0 kcal» / an empty card** (`checkin.tsx:367-371,387-419`).
- **Touch target below the documented minimum.** `Chip` is ≈34 px tall
  (`components/ui/chip.tsx:53-57`, `constants/theme.ts:94,108`) and the workout
  answers are bare numbers in that chip (`checkin.tsx:271-281`) — the primary
  control of step 3 versus `TouchTarget = 48`. Pre-existing component, outside
  the declared files; local padding/min-height in the screen would fix it.
- **Digest step drops the `StepBar`** (`checkin.tsx:284-314`), so the only
  progress affordance disappears and the layout jumps. Keeping it filled 6/6
  would avoid both without claiming a seventh step.
- **Remaining test gaps**: submit failure (`proposal.md:53`), a null plan with an
  adjustment (percentage fallback, `checkin.tsx:400`), `delta_kcal > 0` and
  `delta_kcal: 0`, digest answers across «Atrás», and a double-tap submission.
- **Loading failures still hang.** `Promise.all` rejects if
  `prepareCheckin`/`listCheckins`/`listAdjustments` fails
  (`checkin.tsx:88-107`), leaving the spinner; `latestNutritionPlan` is the only
  call that isolates its own error (`:93`). Pre-existing, out of scope.

## Blockers

- None. Both round-1 blockers are closed and verified by new tests.

## Suggestions

- Make the weight constants a single named pair and reuse them in the copy
  interpolation (`checkin.tsx:117,133`, `i18n/es.ts:40`).
- Switch to the stepper on blur instead of on the first valid keystroke, so
  «78,4» and «300» survive typing (`checkin.tsx:206`); use ±0.5 kg or long-press
  acceleration for the stepper.
- Change `onPress={submit}` to `onPress={() => submit()}` (`checkin.tsx:323`) so
  the press event can never become an override.
- Add the remaining tests, starting with the submit-failure path (error visible,
  answers kept) and a null-plan + adjustment case for the percentage fallback.
- Clear `error` when the step changes (only `submit` clears it today,
  `checkin.tsx:141`).
- Accessibility: expose the weight as `accessibilityRole="adjustable"` with a
  single label («Peso 78,4 kg») and announce the question when the step advances.
- Keep the `StepBar` visible on the digest step; move the result disclaimer above
  the card if canvas §6.5 (`docs/08-diseno/canvas.md:82-83`) is read literally.
- Add a neutral fallback when an adjustment has no notes and no non-zero delta,
  and treat `target_kcal === 0` as «no baseline» (`checkin.tsx:367,389`).
- Record the R8-unreachable consequence as its own memory entry (decision or
  backlog), not only inside `proposal.md`.
- Decide the copy for `workouts` when there is no training plan: with
  `planned = 0` the hint reads «tenías 0 entrenos planificados» while still
  offering 0-6 chips (`checkin.tsx:117-118,269`).
- Resolve the unreachable summary branch and its impossible test fixture
  (`checkin.tsx:98`, `checkin-form.test.tsx:203-222`): drop it or derive «already
  done» from the latest check-in date rather than `week`.
- Enlarge the workout chips for this screen (or bump `Chip` in a tooling ticket)
  to reach the 48 px touch target.
- List `mobile/src/features/checkin/format.test.ts` under `tasks.md` («New
  files») before wrap.

## Verdict

✓ Ready for /nova-wrap
