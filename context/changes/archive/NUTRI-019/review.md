# Review: NUTRI-019

Re-review after fix. Previous verdict was `✗ Needs fixes` because 8/9 declared
files were untracked and absent from the diff. That is now resolved.

## Pre-review checks (deterministic + file presence)

The shipped `novaspec/guardrails/review-checks.sh` is known-broken on this
macOS/BSD-awk monorepo, so checks were run manually.

**Declared files present in the change** — all 9 `## Files to touch` / `## New
files` paths from tasks.md are now STAGED (`git diff --cached --name-only`):

- [✓] `mobile/src/app/(app)/plan.tsx` (M, staged)
- [✓] `mobile/src/api/exercises.ts` (A)
- [✓] `mobile/src/api/exercises.test.ts` (A)
- [✓] `mobile/src/api/recipes.ts` (A)
- [✓] `mobile/src/api/recipes.test.ts` (A)
- [✓] `mobile/src/api/substitutions.ts` (A)
- [✓] `mobile/src/api/substitutions.test.ts` (A)
- [✓] `mobile/src/features/plan/substitution-reasons.ts` (A)
- [✓] `mobile/src/features/plan/plan-screen.test.tsx` (A)

No declared file is left `??` untracked. `docs/01-producto/documento-maestro.md`
and `tasks/README.md` (+ untracked `tasks/epics/`) are out of NUTRI-019 scope
(separate chore) — correctly absent, not flagged.

**mobile/ checks** (run inside `mobile/`):

- [✓] `npm run typecheck` — clean (tsc --noEmit, exit 0)
- [✓] `npm run lint` — clean (expo lint, exit 0)
- [✓] `npm test` — 15 suites, 72/72 tests pass

All present and green → proceeded to the 4-axis review.

## Spec compliance
- [✓] Inline expand-per-row: `ExerciseRow`/`MealRow` each own an `expanded`
  state and render the substitution box inline (plan.tsx:75, 160) — no modal,
  as tasks.md decided.
- [✓] Catalogue alternatives: exercises via `listExercises({ muscle_group })`
  filtered by the row's muscle group (plan.tsx:35-38), recipes via
  `listRecipes()` unfiltered (plan.tsx:122-123); both exclude the current item
  from the list (plan.tsx:38, 123).
- [✓] Reasons filtered by type: `EXERCISE_REASONS` (5 incl. `no_equipment`,
  `injury`) vs `MEAL_REASONS` (4 incl. `missing_ingredients`), wired per row
  (plan.tsx:89, 174). Enum values match `Substitution::REASONS`.
- [✓] Refetch after success: `onSubstituted={load}` re-runs the full
  `latestTrainingPlan()`/`latestNutritionPlan()` load (plan.tsx:51, 136,
  193-201, 247, 264) — no local mutation.
- [✓] Per-row busy guard: `busy` is row-local; "Sustituir" and "Confirmar"
  disable only that row (plan.tsx:69, 91, 154, 176), not the whole screen —
  matches the "cada fila independiente" decision, contrasted with NUTRI-006.
- [✓] Empty state: "No hay alternativas disponibles." with no Confirmar button
  (plan.tsx:79-80, 164-165).
- [✓] Optional reason → `reason: undefined` sent when unset (plan.tsx:49, 134);
  flat body with no resource wrapper matches `params.require(:exercise_id)` /
  `params.require(:recipe_id)` (substitutions.ts:9-28, verified in tests).
- [✓] Failure path: generic Spanish error, expanded section kept so selection
  is not lost (plan.tsx:56-57, 141-142).
- [✓] Tests cover all 3 new API layers and the 5 screen interactions (expand,
  exercise confirm+refetch, meal confirm+refetch, empty, error).

## Conventions
- No issues that block. Named exports for helpers, default export only on the
  expo-router route file (correct), local `type Props`, `StyleSheet.create` at
  the bottom, `@/*` alias, layered API access (screens never call `fetch`),
  tests colocated. No `any`, no `console.*`, no leftover imports or dead code
  in the staged diff.

## Decisions
- No conflicts with any live decision in `context/decisions/`.
- `injury-area-closed-selector.md` (closed selector / enum mirrored from the
  backend, accepting manual mobile↔backend coupling) is honored:
  `substitution-reasons.ts` models `reason` as a closed constant mirroring
  `Substitution::REASONS`, and proposal.md explicitly accepts the same coupling
  cost. Consistent, not contradictory.

## Risks
- Safety net from tasks.md is implemented: additive change on an existing
  screen; substitution UI is an isolated per-row conditional block that does
  not touch the existing load/generate logic; reversible by reverting the
  commit; no backend or API-contract change.
- Documented/accepted residual risks (reason enum drift, sparse
  `muscle_group` catalogue → empty alternatives, no allergen filter on
  recipes) are all out of scope and covered by edge cases or noted as known
  limitations.

## Blockers
- None.

## Suggestions
- Minor: the error text style hardcodes `#d14343` (plan.tsx:289), which the
  mobile convention "colors come from `@/constants/theme`, never hardcoded hex"
  would prefer as a `Brand.*`/theme token. Non-blocking, cosmetic, and there is
  no existing error/danger color token; safe to defer.

## Verdict
✓ Ready for /nova-wrap
