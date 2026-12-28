# Review: NUTRI-106

Scope: committed diff `master...HEAD` (b1b02fc, ce39169, 79e97d9). Uncommitted manual images, docs, context and `screens.json` edits are being written by another agent and were not reviewed. The unchecked docs task (7) is done after review and is not a blocker.

## Pre-review checks
- `review-checks.sh NUTRI-106 master`: diff non-empty. The "Files to touch" parser fails on macOS `awk` (three-argument `match`); `tasks.md` has no such section anyway. No root lint/test scripts, so both were skipped.
- Run by hand: `tsc --noEmit` OK, `expo lint` OK, Jest 52 suites / 406 tests OK, screenshot tool tests 21/21 OK, `expo export --platform web` OK.

## Spec compliance
- [✓] Sectioned `/edit-profile`, prefilled, each section saves on its own, PUT sends only changed fields.
- [✓] "Guardar"/"Descartar" only with changes; emptied body fat sent as `null`; sport grid folded behind "Cambiar deporte".
- [✓] Plan notice, with coach wording for coach-managed accounts. Matches `UpdateProfile` and the `coach_managed_plans?` guard of the regeneration job.
- [✓] Allergy from Perfil in 3 taps; back leaves without saving; reload on each focus; load failure with "Reintentar".
- [✓] Onboarding: sign out on every step (disabled while saving), range message, sex help.
- [✓] Texts via i18n (`es`); no API or DB change.

## Conventions
- No issues. Thin route, shared helpers extracted to `fields.ts`, no dead code or stray prints found.

## Decisions
- No conflicts (closed diet/allergy values, tab-history back, light-only theme).

## Risks
- One regeneration per saved section: accepted in the proposal.

## Blockers
- None.

## Suggestions
- `mobile/src/features/onboarding/edit-profile-screen.tsx` (`save`, `visit !== loadId.current`): if the athlete leaves, comes back and types before the old PUT resolves, the second `load()` replaces those new drafts with the stored values. Narrow window (slow network).
- `edit-profile-screen.tsx` (`section`, `invalid`): emptying a required numeric field greys out "Guardar" with no message, because `rangeError` returns null for an empty value. It matches the closed decision ("non-empty"), but it is the same complaint QA raised about "Siguiente".
- `mobile/src/auth/context.tsx:68` (not changed by this ticket): if the logout call fails, the token is cleared but `setUser(null)` never runs, so the context keeps a stale user. Onboarding still reaches `/login`; a `try/finally` would fix it. `app/(app)/profile.tsx` `doSignOut` does not navigate in that case.

## Verdict
✓ Ready for /nova-wrap
