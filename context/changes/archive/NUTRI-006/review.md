# Review: NUTRI-006 (round 2)

## Pre-review checks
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
Exit code: 0 (non-blocking). Same pre-existing BSD-`awk` portability bug in
`novaspec/guardrails/review-checks.sh` noted in round 1 (still unfixed, still
non-blocking for this verdict — flagged again under Risks). Manual
cross-check of `tasks.md → Files to touch` vs. the diff: all four modified
files and all three new files are present, nothing extra.

No new commits landed on the branch since round 1 (`git diff master...HEAD`
is empty for committed history); the round-1 fixes are in the working tree,
same as the rest of the ticket. Ran the three project scripts manually from
`mobile/` (there's no root `package.json`):

- `npm test`: **62/62 passed** (11 suites, up from 60/60 in round 1 — the two
  new regression tests for the round-1 fixes are present and pass).
- `npm run typecheck` (`tsc --noEmit`): clean, no output.
- `npm run lint` (`expo lint`): clean, no output.

## Spec compliance
- [✓] Add/list/delete an injury from `/(app)/injuries`, persisted via
  `GET/POST/DELETE /v1/profiles/injuries`: unchanged since round 1, still
  correct (`mobile/src/api/injuries.ts`, `mobile/src/app/(app)/injuries.tsx`).
- [✓] Selector zones match `Rules::InjuryZoneMap::ZONES` 1:1: unchanged,
  still verified (`mobile/src/constants/profile-options.ts:39-50`).
- [✓] Navigation ("Lesiones" button, non-tab route): unchanged, still
  correct.
- [✓] No automatic plan regeneration, notice-only text after save/delete:
  unchanged, still correct.
- [✓] **Failure handling on initial list load** (round-1 blocker,
  re-verified): `load()` in `mobile/src/app/(app)/injuries.tsx:29-39` now
  wraps `listInjuries()` in try/catch, sets `loadError` on rejection, and
  `finally` guarantees `setLoading(false)` — the spinner no longer hangs
  forever. A dedicated retry screen (lines 88-96) shows a generic Spanish
  error message and a "Reintentar" button that re-invokes `load()`. Covered
  by the new test `shows a retry option when the initial list fails to load`
  (`mobile/src/features/injuries/injuries-screen.test.tsx:92-104`), which
  mocks a rejected `listInjuries` call, asserts the error copy renders,
  presses retry, and confirms the list loads on the second (resolved) call.
  **Confirmed fixed.**
- [✓] **Concurrent-action guard** (round-1 blocker, re-verified): a derived
  `busy = saving || deletingId !== null` (line 44) now gates both entry
  points — `submit()` returns early if `busy` (line 47) and the "Añadir
  lesión" button is `disabled={!area || busy}` (line 141); `remove()`
  returns early if `busy` (line 65) and *every* row's delete `Pressable` is
  `disabled={busy}` (line 126, not just the row being deleted — the
  round-1 report's specific complaint). Covered by the new test `disables
  adding while a deletion is in flight`
  (`mobile/src/features/injuries/injuries-screen.test.tsx:106-125`), which
  holds a delete promise open, asserts pressing "Añadir lesión" during that
  window does not call `createInjury`, then resolves the delete and confirms
  the list settles. **Confirmed fixed.**
- [✓] Tests: `injuries.test.ts` still 3/3; `injuries-screen.test.tsx` now
  7/7 (5 from round 1 + 2 new regression tests for the fixes above).

## Conventions
No issues, unchanged from round 1. The fixes follow existing patterns in the
same file (`try/catch/finally` mirrors `submit`/`remove`; the `busy` derived
flag is a small, readable addition, not a new abstraction). No dead code, no
stray console output, no leftover imports.

## Decisions
No conflicts, unchanged from round 1. Re-checked against all live decisions
in `context/decisions/` (excluding `archived/`): no new decisions were added
since round 1 that touch this diff's surface; `navigation-gate-fail-open.md`
and `clinical-logic-single-source-of-truth.md` remain the only relevant ones
and both are still correctly respected.

## Risks
- Both round-1 findings are resolved with dedicated regression tests, so
  there's no residual behavioral risk from them.
- Guardrail script (`novaspec/guardrails/review-checks.sh`) still has the
  BSD-awk portability bug from round 1, making the "Files to touch"
  cross-check silently no-op on macOS. Not fixed between rounds; still
  non-blocking for this ticket (manually verified) but worth fixing
  separately so future reviews get a real signal.
- No commits exist yet on the branch (`git diff master...HEAD` is empty) —
  all work, including the round-1 fixes, is still only in the working tree.
  Not a review blocker per se (the diff was reviewed against the working
  tree as instructed), but noted so it isn't mistaken for "nothing to
  review" — /nova-wrap will need to commit this.

## Blockers
None.

## Suggestions
- Optional, not blocking: fix the `awk` portability issue in
  `novaspec/guardrails/review-checks.sh` (still open from round 1) so the
  "Files to touch" check runs on macOS instead of silently skipping.

## Verdict
✓ Ready for /nova-wrap
