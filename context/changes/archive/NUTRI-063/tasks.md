# Plan + tasks: NUTRI-063

## Strategy
Build the screenshot tool first (pure helpers + tests, then seed and capture against the dev stack), run it to produce the images, then write the chapters around them and wire the rule into the repo docs.

## Files to touch
- `README.dev.md`: section "Manual de usuario y capturas".
- `CLAUDE.md`, `factory/agents/docs-writer.md`: rule — each UI ticket updates its chapter + `screens.json`.
- `docs/11-plataforma-entrenador/vision.md`, `docs/README.md`: link to the manual.
- `.gitignore`: `tools/screenshots/node_modules`, `.state.json`.
- `.github/workflows/manual-ci.yml` (new): helper tests + manual check on PRs touching the manual or the tool.
- `tasks/NUTRI-071-*.md`, `tasks/NUTRI-072-*.md` (new) + rows: untranslated admin values; app i18n and layout defects (found while capturing).

## New files
- `tools/screenshots/{package.json,package-lock.json,run.sh,screens.json,accounts.mjs,seed.mjs,serve.mjs,capture.mjs,check-manual.mjs,README.md}`
- `tools/screenshots/lib/{screens.mjs,manual.mjs,static-routes.mjs}` + `tools/screenshots/test/*.test.mjs`
- `docs/manual/README.md`, `docs/manual/{cliente,staff,entrenador}/*.md`, `docs/manual/img/*.png`

## Safety net
- Reversibility: docs + tooling only; revert the PR.
- What can break: nothing at runtime; dev DB gets two tool-owned demo users.
- Rollback plan: revert; delete the two `manual.*@nutriforma.dev` users if wanted.

## Characterization tests (or verification)
- [x] No existing code changes behaviour; mobile/backend gates run as a regression check.

## Tasks (15–60 min)
- [x] 1. Pure helpers (screen list validation, placeholder fill, image names, manual image refs) + `node --test` tests — `tools/screenshots/lib`, `test/`
- [x] 2. Seed demo accounts via API (idempotent) — `seed.mjs`
- [x] 3. Capture with Playwright, desktop + mobile, client + staff — `capture.mjs`, `screens.json`
- [x] 4. One command: export, serve, seed, capture, check — `run.sh`, `check-manual.mjs`, `package.json`
- [x] 5. Run it and commit the images — `docs/manual/img/`
- [x] 6. Manual chapters (README, cliente, staff, entrenador skeleton) — `docs/manual/` (docs-writer)
- [x] 7. Wire the rule and usage into repo docs — `README.dev.md`, `CLAUDE.md`, `factory/agents/docs-writer.md`, vision, `docs/README.md`
- [x] 8. Gates: `node --test`, `check-manual`, mobile typecheck/lint/test/export (untouched, regression)
