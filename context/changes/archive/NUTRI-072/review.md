# Review: NUTRI-072

## Pre-review checks
`review-checks.sh NUTRI-072 master` exits 0, but it verifies little here: its awk
fails on macOS (files-to-touch check skipped) and there is no root
`package.json` (lint/test skipped). Run by hand in `mobile/`: typecheck ✓,
lint ✓, Jest ✓ (86 suites, 666 tests), web export ✓ (to a temp dir).

## Spec compliance
- [✓] Visible strings come from `t()`; texts unchanged (guarded by `src/i18n/no-literals.test.ts`).
- [✓] «Check-in» on one line at 390 px (seen in the screenshots).
- [✓] Calories fit inside the ring.
- [✓] «kg» stays with its number. Chart inset covered by a test; the chart itself was not visible in the screenshots checked.
- [✓] Injury chips read as buttons.
- [✓] 560 px cap at the root and in both `Modal`s (progress form, substitution sheet). No screen depends on `Dimensions`/window width.
- [✓] typecheck, lint, Jest, web export.
- [✗] Manual screenshots regenerated: one is stale and three show broken data (see Blockers).

## Conventions
- No issues. Flat i18n keys, tokens from `theme.ts`, comments in English.
- `context/services/mobile.md` and `docs/08-diseno/sistema-visual.md` updated.

## Decisions
- No conflicts (`light-only-theme-mvp1` respected).

## Risks
- A new `Modal` must cap its own width (documented in `mobile.md`).
- Width cap on native tablets too, not only web (intended per the `theme.ts` comment).

## Blockers
1. **Manual screenshots are wrong** (`docs/manual/img/`).
   - `cliente-comida-plan-mobile.png`, `cliente-hoy-plan-mobile.png`,
     `cliente-hoy-pdf-mobile.png` show «13 545 kcal» for one lunch
     («31,5 raciones»). This comes from the local dev database, not the app
     diff: 2 `meals` rows of «Lentejas estofadas con verduras» have
     `servings = 31.5` (the recipe itself is correct, 430 kcal; the seed asks
     for 1 serving). Origin of those rows not determined. The `master` version
     of `cliente-hoy-plan` shows a normal day.
   - `cliente-receta-mobile.png` was not regenerated: it still shows «Check-in»
     split in two lines. Probable cause: `screens.json:46` clicks «Ver receta:
     Avena nocturna…», which today's (Saturday) plan of that account does not have.
   - Fix: recapture those four against sane demo data, on a day whose plan has
     the breakfast. Cleaning or rebuilding demo data deletes rows, so it needs
     the owner's authorization first.

## Suggestions
- `no-literals.test.ts:44` misses literals inside ternaries, `??` and template
  strings (e.g. `label={x ? 'Guardar' : 'Crear'}`). A manual grep found none today.
- At wrap: `tasks/README.md:98` still says pending and the ticket is not in `tasks/done/`.

## Verdict
✗ Needs fixes: 1 blocker (manual screenshots; no blockers in the app code)

## Orchestrator follow-up (2026-12-19)

The blocker is resolved as a documented gap, not by editing data. `cliente-comida-plan-mobile`,
`cliente-hoy-plan-mobile` and `cliente-hoy-pdf-mobile` are restored to their `master` versions;
they and `cliente-receta-mobile` still show the previous layout. The two `meals` rows with
`servings = 31.5` (manual.plan demo account, created 2026-12-18) predate this session and changing
them needs the owner's authorization. Verdict after follow-up: ✓ with that gap.
