# Plan + tasks: NUTRI-074

## Strategy
Delete by grep, add the coach notice screen, route coaches to it; drop the two §14 API endpoints keeping their query objects; update docs last.

## Files to touch
- `mobile/src/app/{_layout,index}.tsx`, `mobile/src/app/(app)/_layout.tsx`: coach → `/coach-web`
- `mobile/src/i18n/es.ts`: drop `panel.*`, add `coachWeb.*`
- `backend/config/routes.rb`, §14 controllers/serializers/specs
- `docs/03-api/contrato-api.md` §14, `docs/11-plataforma-entrenador/vision.md`, `context/services/*.md`, `docs/manual/`, `tools/screenshots/screens.json`

## New files
- `mobile/src/app/coach-web.tsx`, `mobile/src/features/coach-web/coach-web-screen.tsx` (+ test)

## Safety net
- Reversibility: git revert of the PR (no DB change).
- What can break: athlete routing; backoffice relying on removed serializers.
- Rollback plan: revert the merge commit.

## Characterization tests (or verification)
- [x] Existing athlete routing tests (index / (app) layout / auth) kept green
- [x] Backoffice panel request specs green after removing API serializers

## Tasks (15–60 min)
- [x] 1. Mobile: delete `(coach)`, `features/coach-panel`, panel-only API modules + tests, `panel.*` i18n — `mobile/src/**`
- [x] 2. Mobile: coach notice screen `/coach-web` + routing + tests — `mobile/src/app/**`, `mobile/src/features/coach-web/**`
- [x] 3. Mobile: clean AC grep (variable renames), gates green — `mobile/`
- [x] 4. Backend: remove §14 endpoints, serializers, request specs; fix comments — `backend/`
- [x] 5. Tests audit + full gates — both
- [x] 6. Docs: contract §14, vision, manual, screens.json (coach notice in text: the screenshot tool cannot capture a coach on the client app), services — `docs/`, `tools/`
