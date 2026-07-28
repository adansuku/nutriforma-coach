# Review: NUTRI-009

## Pre-review checks
Deterministic guardrail run: `bash novaspec/guardrails/review-checks.sh NUTRI-009 master`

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
Exit code: 0 (non-blocking).

The script's "Files to touch" check silently no-ops on this machine's BSD
`awk` (no support for the gawk-only `match(..., m)` capture-array form), and
the lint/test checks no-op because they look for `package.json` at the repo
root, not `mobile/package.json`. Neither is a real failure of the change —
they're blind spots in the script on this environment — so they were
verified manually instead of trusted at face value:

- **Files to touch / New files** (`tasks.md`): all 7 declared files
  (`progress.tsx`, `package.json`, `measurements.ts`,
  `measurements.test.ts`, `line-chart.tsx`, `line-chart.test.tsx`,
  `progress-screen.test.tsx`) are present in the diff. Two additional files
  not in the original plan (`field.tsx`, `jest.reanimated-setup.js`) are
  present but explicitly called out and justified inline in `tasks.md` task
  11 (accessibility bug fix found in passing; jest infra blocker for
  reanimated) — not a silent scope violation.
- `npm run typecheck` (mobile/) → clean.
- `npm run lint` (mobile/) → clean.
- `npm test` (mobile/) → **9 suites, 52 tests, all pass** (includes the
  4/4 + 4/4 + 5/5 breakdown reported in `tasks.md`).
- `npx expo export --platform web` (mobile/) → bundles successfully,
  `/progress` and `/(app)/progress` routes present in output — confirms
  `react-native-svg` doesn't break the web bundle (the risk flagged in
  `proposal.md`).

The branch itself has no commits ahead of `master` — all work is in the
working tree (staged/unstaged + untracked). This was accounted for when
assembling the full diff (`git diff master...HEAD` + `git diff HEAD` +
untracked files under `mobile/`).

## Spec compliance
- [✓] `mobile/src/api/measurements.ts` with `Measurement`, `MeasurementInput`,
  `ProgressPoint`, `ProgressSeries` types + `listMeasurements()`,
  `createMeasurement(input)`, `getProgress({ from?, to? })` — same pattern as
  `checkins.ts` (uses shared `request()`, same wrapper convention).
- [✓] `POST /measurements` wrapped as `{ measurement: input }` — verified in
  `measurements.ts:414` and covered by
  `measurements.test.ts:334` ("verify the wrapper").
- [✓] Built against the 4 real `/progress` series (`weight`, `adherence`,
  `performance`, `energy`); microbiota series correctly excluded per the
  closed decision in `proposal.md`.
- [✓] Registration form: weight required (submit button disabled without
  it, `progress.tsx:544`), `body_fat_pct` optional, date defaults to today
  with no visible field (matches the closed decision — acceptance criteria
  don't require a date picker).
- [✓] Charts via `react-native-svg` + a hand-rolled line component
  (`line-chart.tsx`), no third-party charting library.
- [✓] Empty state: "Aún no tienes medidas" card instead of a broken/empty
  chart (`progress.tsx:513-519`).
- [✓] After registering a measurement, `/progress` + `/measurements` are
  re-fetched (not hand-appended) so the chart reflects the server's real
  data — verified by `progress-screen.test.tsx:735` asserting
  `getProgress` is called twice.
- [✓] Chart entrance microanimation gated on `useReducedMotion()`
  (`progress.tsx:450,506-507`) — no automated test exercises the
  `reducedMotion === true` branch (jest setup always mocks it `false`); this
  matches `proposal.md`'s own "Verification without automated tests"
  section, which lists this as a manual check, not an automated one. Not a
  gap introduced by this review — flagged as a suggestion below, not a
  blocker.
- [✓] A series with no data doesn't render its card and doesn't break the
  others — `SERIES.filter(...)` (`progress.tsx:524`), covered by
  `progress-screen.test.tsx:722` ("does not show a card for a series with
  no data").
- [✓] Network error on submit → generic Spanish message, form doesn't
  clear on failure (`progress.tsx:490-494`, covered by
  `progress-screen.test.tsx:756`).
- [✓] Tests present and passing: `measurements.test.ts` (4/4),
  `line-chart.test.tsx` (4/4 — empty, single point, multiple points, zero
  range), `progress-screen.test.tsx` (5/5).
- [✓] All three success criteria from `proposal.md` are satisfied and
  covered by tests or manual verification as scoped.

## Conventions
No issues. Style, naming and structure match the codebase:
- `measurements.ts` mirrors `checkins.ts` exactly (same `request()` usage,
  same type-then-function layout, same JSDoc-style inline comments).
- `progress-screen.test.tsx` mirrors `checkin-form.test.tsx` (same
  `jest.mock`, typed mock casts, `waitFor`/`screen` usage).
- The `eslint-disable react-hooks/set-state-in-effect` in `progress.tsx:470`
  is commented with the reasoning (all `setState` calls happen after an
  `await`, never synchronously in the effect body) — consistent with
  `lint-debt-fix-dont-silence.md`'s spirit (fix or justify, don't silence
  blindly); here the case is genuinely different from the violations that
  decision documents, and the justification is inline, not a bare disable.
- No dead code, stray prints, or leftover imports found in the diff.
- `Collapsible` (`components/ui/collapsible.tsx`) was correctly *not* copied
  as the animation pattern — it uses `FadeIn` unconditionally with no
  `useReducedMotion()` gate. `proposal.md`/`tasks.md` explicitly flag it as
  "scaffold original de Expo, no del patrón real" and use Reanimated's own
  `useReducedMotion()` hook instead. Verified this claim against the actual
  file — accurate.

## Decisions
No conflicts. Checked against all live decisions in `context/decisions/`
(excluding `archived/`): `api-base-hosturi-over-platform`,
`clinical-logic-single-source-of-truth`,
`data-define-shared-factory-for-defaults`, `e2e-specs-against-real-seed`,
`lint-debt-fix-dont-silence`, `navigation-gate-fail-open`,
`pundit-scope-first-then-authorize`. None govern this surface (mobile
progress/measurements UI) except `lint-debt-fix-dont-silence` in spirit,
addressed above with no violation.

## Risks
- `react-native-svg` as a new dependency — risk called out in `proposal.md`,
  verified: `npx expo export --platform web` compiles successfully with the
  `/progress` route present in the output bundle.
- Hand-rolled chart edge cases (empty array, single point, zero range) —
  all three handled defensively in `line-chart.tsx` (early return for
  `data.length === 0`, midpoint x for `data.length === 1`, `range || 1` to
  avoid a divide-by-zero) and covered by dedicated tests.
- No new risks identified beyond what `proposal.md`/`tasks.md` already
  flagged and mitigated.

## Blockers
None.

## Suggestions
- Consider adding a test that mocks `useReducedMotion()` returning `true`
  and asserts the chart cards render as a plain `View` (no
  `Animated.View`/`FadeIn` entering prop) — currently this branch is only
  verified manually per `proposal.md`. Non-blocking: the spec itself scopes
  this as a manual check, not an automated one.
- The guardrail script's "Files to touch" detection silently no-ops on
  BSD `awk` (macOS default), and its lint/test detection assumes a
  root-level `package.json`/lockfile, which doesn't match this monorepo's
  `mobile/` subfolder layout. Both degrade to "skip" rather than failing
  loudly, so the deterministic gate isn't actually exercising those checks
  on this ticket (or, likely, prior mobile tickets). Worth a fix to
  `novaspec/guardrails/review-checks.sh` at some point — flagged here since
  it's an infra concern, not part of NUTRI-009's scope.

## Verdict
✓ Ready for /nova-wrap
