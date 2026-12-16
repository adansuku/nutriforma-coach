# NUTRI-063: User manual with automatic screenshots

## Story
As the owner, I want a user manual for coaches, clients and staff whose screenshots regenerate with one command, so that the manual never goes stale.

## Goal
`docs/manual/` with one chapter per actor and `tools/screenshots/run.sh` that recaptures every image without manual steps.

## Context
- Vision §Documentación y manual de usuario: Playwright over the Expo web build and the backoffice, demo data, images in `docs/manual/img/`.
- No demo athlete exists yet (NUTRI-030/065 pending). Only the dev admin is seeded.
- Coach panel (NUTRI-05x) does not exist yet.

## Scope
### In scope
- `docs/manual/README.md` + one folder per actor (`cliente/`, `staff/`, `entrenador/`) with task-oriented chapters + `docs/manual/img/`.
- `tools/screenshots/` (Node + Playwright, Chromium headless): `screens.json` (declarative list), `seed.mjs` (demo accounts via the public API), `capture.mjs`, pure helpers in `lib/` with `node --test` unit tests, `check-manual.mjs` (manual ↔ screens consistency).
- `tools/screenshots/run.sh`: export web (`npx expo export --platform web`), serve it (`serve.mjs`), seed, capture desktop + mobile, check.
- Usage in `README.dev.md`; rule "each UI ticket updates its chapter + screens" in `CLAUDE.md`, `factory/agents/docs-writer.md` and the vision doc.
- Client and staff chapters with today's screens; coach chapter as a skeleton.

### Out of scope
- Internal admin manual (NUTRI-040). Demo dataset for sales (NUTRI-030/065). CI job for screenshots.

## Closed decisions
- Demo accounts: tool-owned, created through the public API (idempotent login-or-register): `manual.cliente@nutriforma.dev` (profile + plans + 3 measurements) and `manual.nuevo@nutriforma.dev` (no profile → onboarding). Staff: seeded dev admin. Provisional until NUTRI-030 provides demo data.
- No backend change: API seeding only works in development (CORS `*`, dev admin seed); `run.sh` refuses if `/up` is not 200.
- Serve `mobile/dist` with own `serve.mjs` (resolves dynamic routes `[id].html`; `npx expo serve` answers 404 there); port 8090 to avoid Metro's 8081.
- Viewports: desktop 1440×900, mobile 390×844 (DPR 2). `reducedMotion: reduce`, locale `es-ES`, timezone `Europe/Madrid`.
- Image name: `<screen>-<viewport>.png`. Dynamic ids via `{placeholders}` filled from seed state.
- Tool lives outside `mobile/` with its own `package.json` so Playwright never enters the app bundle.

## Expected behavior
- Normal: `tools/screenshots/run.sh` exits 0 and rewrites every PNG in `docs/manual/img/`; `check-manual` passes.
- Edge cases: `--only <name>` captures a subset; `SKIP_EXPORT=1` reuses `mobile/dist`.
- Failure: backend down → clear message, exit 1; a screen whose `waitFor` text never appears → fails naming the screen.

## Success criteria
- One command regenerates all images; `node --test` green; mobile/backend gates untouched and green.

## Architectural impact
- Affected services: tooling, docs (no runtime code)
- Referenced decisions: none
- Requires a new decision?: no

## Verification without automated tests
1. `bin/dev up -d && tools/screenshots/run.sh`
2. Check `docs/manual/img/*.png` updated and chapters render on GitHub.

## Risks
- Seeding leaves two demo users in dev DB: documented, tool-owned, separate emails.
- Animations/fonts not settled at capture → `reducedMotion`, wait for `waitFor` text + network idle.
