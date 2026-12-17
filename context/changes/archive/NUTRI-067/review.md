# Review: NUTRI-067

Second pass. The first pass found 1 blocker (no `unfilled_meals` notice after
onboarding). It has been fixed in the working tree and is re-reviewed below.

## Pre-review checks
`bash novaspec/guardrails/review-checks.sh NUTRI-067 master` → passes, with caveats:
- ✓ Diff is non-empty.
- The "Files to touch" check is **silently skipped**. The script's `awk` uses the
  gawk-only `match(..., m)`, which fails on macOS BSD awk and falls through to
  "no 'Files to touch' section". Verified by hand: all 8 declared files appear in
  `git diff HEAD`, and `multi-option-group.tsx` (+ test) is untracked.
- Lint and test are skipped because there is no root `package.json`. Ran the mobile
  gates by hand on the current tree: `tsc --noEmit` exit 0, `expo lint` exit 0,
  `jest --ci` 45 suites / 309 tests passed.

## Spec compliance
- [✓] Multi-select chips for diet and allergies in the wizard (onboarding + edit
  profile): `wizard.tsx` steps 12–13 use `MultiOptionGroup`.
- [✓] `ProfileInput.diet_prefs` / `allergies` → `string[]`. Both are always sent,
  empty arrays included (`wizard.tsx:131-132`). The backend permits `diet_prefs: []` /
  `allergies: []` (`profiles_controller.rb:38`), so editing can clear them.
- [✓] The closed values match `Profile::DIET_PREFS` / `ALLERGIES` exactly
  (`backend/app/models/profile.rb:19-20`). i18n labels `profile.diet.*` /
  `profile.allergy.*`. `marisco` is labelled «Pescado y marisco».
- [✓] `MultiOptionGroup` has the same style as `OptionGroup`, with
  `accessibilityRole="checkbox"` and `accessibilityState.checked`. The order of the
  values follows the options.
- [✓] Edit-profile prefill drops unknown values (`knownValues`). Tested in
  `edit-profile-screen.test.tsx`.
- [✓] A 422 shows `e.message`; any other error shows the i18n text (onboarding +
  edit profile, with tests). The hardcoded texts in `edit-profile.tsx` moved to i18n.
- [✓] `unfilled_meals` notice in Plan, now on both generation paths:
  - Generation from Plan: `plan.tsx` `generate()` sets `hasUnfilledMeals` from the
    response.
  - Onboarding's automatic generation: `onboarding.tsx` reads
    `plans?.[1].unfilled_meals` and replaces to `/(app)/plan?unfilled=1`. `plan.tsx`
    seeds `hasUnfilledMeals` from `useLocalSearchParams().unfilled === '1'`.
  - `refreshProfile()` is awaited before `router.replace`, so the `(app)` gate
    (`hasProfile === false → /onboarding`) does not bounce the redirect or drop the
    query.
  - If generation fails, `.catch(() => null)` keeps `unfilled = false`, which is
    correct.
- [✓] Jest covers the array payload, the prefill, the 422 and the `unfilled_meals`
  notice. The notice tests cover Plan generation, landing with `?unfilled=1`, the
  no-notice case, and onboarding forwarding the flag.

## Conventions
- Code and comments are in English and user-facing text goes through i18n. Naming
  matches the surrounding code. No dead code and no leftover imports; `tsc` and lint
  are clean.
- Nit: in `edit-profile.tsx:78-79` the `@/constants/profile-options` import sits after
  `@/features/...`. Lint accepts it, but it breaks the alphabetical grouping used
  nearby.
- Docs updated: `context/services/mobile.md`, the decision's "Accepted cost", and the
  client manual. `hoy.md` now covers both the end of the initial form and «Generar mi
  plan». New `screens.json` entries with regenerated captures.

## Decisions
- `diet-allergies-closed-values.md`: followed. The values are identical and its
  "Accepted cost" was updated.
- `injury-area-closed-selector.md`: same closed-chip pattern. The lists are kept in
  sync by hand, and a comment in `profile-options.ts:205-208` points to the model.
- No conflicts.

## Risks
- Safety net from `tasks.md` is in place. Mobile only (no backend or DB changes), so a
  revert is enough. The existing wizard test still passes with the payload updated to
  arrays.
- Saving edit profile drops unknown legacy diet/allergy values from the DB. This is
  intended (closed decision), and it is needed anyway because the backend validates
  inclusion whenever the array changes.
- `hasUnfilledMeals` only resets on the next `generate()`. While the Plan tab stays
  mounted, the notice can outlive a later regeneration (for example, after a
  check-in). On web, `?unfilled=1` stays in the URL, so a reload shows the notice
  again. Low impact, not blocking.

## Blockers
- None. The first-pass blocker (`onboarding.tsx:43` discarded `unfilled_meals`) is
  fixed and tested.

## Suggestions
- Reset `hasUnfilledMeals` when the shown plan changes (for example, in `load()` when
  the nutrition plan id differs). Optionally clear the `unfilled` param after reading
  it (`router.setParams({ unfilled: undefined })`) so a web reload does not show the
  notice again.
- Fix `novaspec/guardrails/review-checks.sh` so it runs on BSD awk (or calls `gawk`)
  and runs the gates under `mobile/`. Today it passes macOS reviews without checking
  declared files, lint or tests. This is framework tooling, outside this ticket.
- Nit: the import order in `edit-profile.tsx`.

## Verdict
✓ Ready for /nova-wrap
