# NUTRI-074: Remove the coach panel from the Expo app (no dead code)

## Story
As the product owner, I want the Expo app to be athlete-only with no leftover coach-panel code, so that the coach works only in the web `/admin` (NUTRI-073) and the app stays lean.

## Goal
A coach account opening the app sees one simple screen pointing to the web panel; every file, API function, type and i18n key that only the app panel used is gone, and so are the two API endpoints only that panel consumed (§14).

## Context
Owner decision 2026-12-17: coach screens live in `/admin`, the app is athlete-only. NUTRI-050 built `(coach)`/`/panel` in Expo; NUTRI-073 replaced it on the web. The owner asked for no dead code.

## Scope
### In scope
- mobile: delete `src/app/(coach)/`, `src/features/coach-panel/` (+ tests), `src/api/clients.ts`, `src/api/organizations.ts`, `src/api/dashboard.ts` (+ tests), all `panel.*` i18n keys.
- mobile: role routing — `index.tsx` and `(app)/_layout.tsx` send `role === 'coach'` to a new public-in-stack screen `/coach-web`; root `_layout.tsx` drops `(coach)` and registers `coach-web`.
- mobile: new `src/app/coach-web.tsx` + `src/features/coach-web/` screen: title «Tu panel de entrenador está en la web», short body, button that opens `${API_BASE}/admin` (`Linking.openURL`), «Cerrar sesión» button; guests → `/login`, non-coach → `/`.
- mobile: rename local variables named `coach` passed as `(coach)` in athlete code/tests so the AC grep is clean (no behaviour change).
- backend: delete `V1::OrganizationDashboardsController`, `V1::ClientOverviewsController`, their routes, `CoachDashboardSerializer`, `ClientOverviewSerializer` and request specs. Keep `CoachDashboardQuery`, `ClientOverviewQuery`, `CoachClientPolicy#overview?` (used by the backoffice).
- docs: contract §14 removed (note pointing to `/admin/panel`), `vision.md`, `context/services/{mobile,backend}.md`, manual: no app-panel content; `screens.json` has no `/panel` app screens (already true — verify) + a capture for the coach notice screen.

### Out of scope
- Anything the athlete sees; §9/§10/§11–§13 API endpoints (coach-platform API, still documented, no DB change).

## Closed decisions
- Coach notice route: `/coach-web` (not under `/panel`).
- Web link: `${API_BASE}/admin` — backoffice is served by the same Rails app as the API.
- Open link with RN `Linking.openURL` (no new dependency).
- §9/§10.1 organization/client endpoints stay: they are the coach-platform API (NUTRI-043/044), not panel-only (🟡 AUTOPILOT).
- No DB changes.

## Expected behavior
- Normal: athlete with/without coach → same flow as before (welcome/onboarding/plan, «Tu entrenador», join).
- Coach logs in → `/coach-web`; tapping the link opens `/admin`; «Cerrar sesión» → welcome.
- Edge: coach deep-links `/plan` → redirected to `/coach-web`. Athlete hitting `/coach-web` → `/`.
- Failure: `openURL` rejects → ignored silently (no crash).

## Success criteria
- `grep -rn "coach-panel\|(coach)\|/panel" mobile/src` finds nothing (beyond link text, if any).
- mobile gates green: typecheck, lint, test:ci, expo export web.
- backend: RSpec, RuboCop, Brakeman green; `GET /v1/organizations/:id/dashboard` and `.../clients/:id/overview` → 404 (no route).

## Architectural impact
- Affected services: mobile, backend
- Referenced decisions: `coach-web-session-warden-scope.md`, archived `coach-panel-route-group-under-panel.md`
- Requires a new decision?: no

## Verification without automated tests
### Manual flow
1. Log in as coach in Expo web → notice screen; click link → `/admin` opens.
2. Log in as athlete → plan as before.

### What to check
- API/UI: no `/panel` routes in the exported web bundle.

## Risks
- Removing a file still imported by athlete code: typecheck + export catch it.
