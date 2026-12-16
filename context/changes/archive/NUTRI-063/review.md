# Review: NUTRI-063

## Pre-review checks
- `review-checks.sh NUTRI-063 master`: known macOS false pass (BSD `awk`, `context/gotchas/review-checks-false-pass-macos.md`); no root lint/test. Checked by hand:
  - `tools/screenshots`: `npm test` (node --test) 13/13, also on Node 22 (CI's `.nvmrc`).
  - `tools/screenshots/run.sh` from scratch (export + serve + seed + capture + check): exit 0, 31 images, `Manual check OK: 14 chapter(s), 31 image(s)`, no warnings. Re-run reuses the demo accounts (idempotent).
  - Mobile (untouched, regression): typecheck, lint, Jest 31 suites / 153 tests, `expo export --platform web` green. Backend untouched: no RSpec run needed.

## Spec compliance
- [✓] `docs/manual/README.md` + `cliente/` (6), `staff/` (6), `entrenador/` (skeleton); every image is referenced, links relative.
- [✓] `tools/screenshots/`: Playwright Chromium headless, declarative `screens.json`, desktop 1440×900 + mobile 390×844, login with demo accounts through the real login screens.
- [✓] One command `run.sh`, documented in `README.dev.md` and `tools/screenshots/README.md`; `--only` and `SKIP_EXPORT=1`.
- [✓] Rule "each UI ticket updates its chapter + screens" in `CLAUDE.md`, `factory/agents/docs-writer.md`, vision doc.
- [✓] No backend or API change: contract and schema untouched (nothing to update).
- Deviation (recorded in spec): own `serve.mjs` instead of `npx expo serve`, which 404s on dynamic routes (`/training/<id>`); first run captured "Not Found".

## Conventions
- Code and comments in English, manual in Spanish. No user-facing strings added to the product. Pure helpers separated from IO and unit-tested.

## Decisions
- No architectural decision. Provisional demo accounts until NUTRI-030/065 (AUTOPILOT).

## Risks
- PNGs (~4.6 MB) are committed; each full regeneration rewrites them (dates on screen change daily). Acceptable now; regenerate per ticket with `--only` where possible.
- Staff captures show pre-existing dev-DB rows (test users, "Borrador oculto"); not created here, not deleted (DB rule). NUTRI-030/065 bring clean demo data.
- Defects visible in the captures → NUTRI-069 (login), NUTRI-071 (admin values), NUTRI-072 (app i18n + layout).

## Blockers
- None.

## Verdict
✓ Ready for /nova-wrap
