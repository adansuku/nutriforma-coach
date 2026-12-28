# Review: NUTRI-008 (round 2 — re-review after blocker fix)

This is a follow-up to round 1, which found 1 blocker (clinical disclaimer
under-triggering) and 2 non-blocking suggestions (hardcoded error color,
fire-and-forget `createInjury`). This round verifies the claimed fix.

## Pre-review checks
- Read `proposal.md`, `tasks.md` (including the new "Review round 1 — fix
  aplicado" section), and the round-1 `review.md` (recovered from git history
  before being overwritten by this report) to get the exact blocker text and
  both suggestions.
- Full diff read against `master`: `mobile/src/app/(app)/checkin.tsx` (the
  only file with a diff against master's stub — 273 lines changed),
  `mobile/package.json` (jest `moduleNameMapper` addition, unchanged from
  round 1). New untracked files re-read in full: `mobile/src/features/checkin/
  clinical.ts` (new this round), `mobile/src/features/checkin/checkin-form.test.tsx`
  (2 new regression tests added this round), `mobile/src/features/checkin/
  scale-labels.ts` (unchanged from round 1, re-read for `DIGEST_TRANSIT_NORMAL_RANGE`).
- Cross-checked `needsClinicalDisclaimer` against the actual backend rule:
  `backend/app/domain/rules/checkin_rules/rule_r10.rb`.
- Confirmed via `git status`/`git diff` that no other file in the diff changed
  beyond what the fix required — `checkins.ts`, `injuries.ts`, `format.ts`
  untouched since round 1.

## Spec compliance
- Success criterion from `proposal.md` ("El disclaimer clínico aparece si el
  ajuste gobernante es R10 o si se marcan señales digestivas fuera de
  rango") — now met in both the live form and the summary view. Previously
  only met by accident (form case) and not at all (summary case).
- All other spec points already verified compliant in round 1 are unchanged
  in this diff (scale labels provisional-marked, injury flow independent of
  `discomfort`, no new i18n lib, delta formatting, wrapped `checkin:` body,
  "already checked in" state) — re-confirmed by re-reading `checkin.tsx` in
  full; no regressions introduced by the fix.

## Conventions
- `clinical.ts` is a plain, dependency-free function module (POROs-in-TS style
  consistent with the rest of `features/checkin/`), named export, no `any`.
  Matches existing conventions (`format.ts`, `scale-labels.ts`).
- Error color: `checkin.tsx:278` now reads `color: '#d14343'`, matching the
  pre-existing hardcoded error-red already used in `onboarding.tsx` and
  `edit-profile.tsx`. The round-1 suggestion (reuse `#d14343` instead of the
  novel `#c0392b`) was applied exactly as suggested.

## Decisions
- No new contradiction with any live decision in `context/decisions/`. Same
  conclusion as round 1: mobile's hardcoded-Spanish-copy pattern is a
  documented, accepted precedent distinct from the backend's `I18n.t` rule.

## Verification of the fix itself

**1. Does `needsClinicalDisclaimer` mirror `rule_r10.rb`'s condition?**
Yes, exactly.
- Backend (`rule_r10.rb:11`): `applies?` → `ctx.digest_bloating.to_i >= 2 ||
  transit_off?`, where `transit_off?` (lines 22-25) is Bristol `t.between?(1,2)
  || t.between?(6,7)` — i.e. "off" is outside `3..5`.
- Mobile (`clinical.ts:7-18`): `bloatingHigh = digestBloating >= 2`,
  `transitOff = digestTransit < 3 || digestTransit > 5` (via
  `DIGEST_TRANSIT_NORMAL_RANGE = [3, 5]` from `scale-labels.ts:38`), combined
  with `rule === 'R10'` via OR. Bitwise equivalent to the backend condition,
  plus the `rule === 'R10'` fallback for cases where the raw signals aren't
  available but the rule outcome is (defensive, not harmful — R10 firing
  implies the underlying condition was true anyway).

**2. Is `showOutcomeDisclaimer` computed from the historical record, not the form?**
Yes. `checkin.tsx:137-143`:
```
const showOutcomeDisclaimer = outcome
  ? needsClinicalDisclaimer({
      digestBloating: outcome.checkin.digest_bloating,
      digestTransit: outcome.checkin.digest_transit,
      rule: outcome.adjustment?.rule,
    })
  : false;
```
`outcome.checkin` is either the freshly-created `result.checkin` or the
historical `existingCheckin` fetched from `GET /checkins` (`checkin.tsx:132`).
Neither path touches `form`. This directly fixes the round-1 bug where the
summary view read `form.digest_transit` (always empty/`EMPTY_FORM` in that
branch).

**3. Is `showFormDisclaimer` still correct for the live/in-progress case?**
Yes. `checkin.tsx:145-148`:
```
const showFormDisclaimer = needsClinicalDisclaimer({
  digestBloating: form.digest_bloating ? Number(form.digest_bloating) : null,
  digestTransit: form.digest_transit ? Number(form.digest_transit) : null,
});
```
Correctly reads live form state, no `rule` passed (none exists pre-submit) —
`needsClinicalDisclaimer` degrades gracefully since `rule` is optional and
`undefined !== 'R10'`.

**4. Do the two new regression tests exercise the actual bug scenario?**
Yes, precisely the reported bug. In `checkin-form.test.tsx`:
- `"shows the clinical disclaimer in the summary when bloating is high, even
  under a non-R10 governing rule"` (lines 98-115): `existing = { ...,
  digest_bloating: 3, digest_transit: 4 }` (bloating high, transit normal),
  `adjustment.rule = 'R1'` (non-R10). Renders the **summary view** (checkin
  already exists) and asserts the disclaimer text is present. This is exactly
  the scenario the round-1 blocker described as broken (bloating>=2 under a
  rule other than R10, in the summary path specifically).
- `"does not show the clinical disclaimer in the summary when digestive
  signals are normal"` (lines 117-131): same shape but `digest_bloating: 0`,
  asserts the disclaimer is absent — guards against a naive fix that shows
  the disclaimer unconditionally in the summary.
Both tests target the **summary/outcome** path (via `existingCheckin`/
`existingAdjustment`, not `createCheckin`), which is exactly where the
original bug lived. Confirmed passing (see below).

**5. Any other blocker left unaddressed?**
No. The round-1 report had exactly 1 blocker (the disclaimer) and 2
suggestions:
- Hardcoded color (`#c0392b` → `#d14343`): fixed, verified above.
- Fire-and-forget `createInjury` (`checkin.tsx:112-116`): left as-is, silent
  `.catch(() => {})`, identical to round 1. This was flagged as a suggestion
  only, not a blocker, in round 1 — correctly left unaddressed per the task
  instructions and consistent with `tasks.md`'s own note that only the
  disclaimer and the color were fixed.

## Verification commands (run directly in `mobile/`, not taken from `tasks.md`)
- `npm run typecheck` → clean, no output, exit clean.
- `npm run lint` → clean, no errors/warnings (`expo lint` produced no output).
- `npm test` → `Test Suites: 6 passed, 6 total`, `Tests: 39 passed, 39 total`
  (up from 37 in round 1 — the 2 new regression tests in
  `checkin-form.test.tsx`, which now has 7 tests total). Matches `tasks.md`'s
  claim of "39/39 tests (7/7 en checkin-form)" exactly.

No other files in the diff changed since round 1 beyond `checkin.tsx` (now
importing and using `needsClinicalDisclaimer`) and the new `clinical.ts` +
2 new test cases — confirmed via `git status`/`git diff master -- mobile/`.

## Risks
None outstanding. The fix is a single source of truth (`needsClinicalDisclaimer`)
consumed identically by both call sites, which directly addresses the
round-1 root cause (duplicated, divergent logic) rather than patching each
call site separately — this was also round 1's own suggested follow-up, and
it was implemented as suggested rather than deferred.

## Blockers
None.

## Suggestions
- (Carried over from round 1, still open, still non-blocking) `checkin.tsx:112-116`
  — `createInjury(...).catch(() => {})` gives the user no feedback if the
  injury report fails to save after a successful check-in. Consider a small
  inline note on the result screen if this write fails. Not required for
  this ticket's scope.

## Verdict
✓ Ready for /nova-wrap
