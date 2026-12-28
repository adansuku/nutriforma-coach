# NUTRI-050: Panel del entrenador: estructura, navegación y clientes

## Story
As a coach, I want a desktop-first panel in the web app, so that I see my clients, open their file and invite new ones.

## Goal
Route group `(coach)` in the Expo app (web-first, usable on tablet/phone) with sidebar, home (dashboard), clients list + file + invite, and organization settings (owner). Two read-only backend endpoints feed the home and the client file.

## Context
The coach has no interface (vision §Dónde vive cada interfaz). Backend 043/044 already expose organizations, members, invitations and clients; nothing exposes a client's profile/progress to the coach, nor a dashboard.

## Scope
### In scope
- Backend (read-only, no migrations):
  - `GET /v1/organizations/{org}/dashboard` — `view_clients` reach: counts (active, invited), `pending_checkins`, `skipped_sessions`, `alerts`.
  - `GET /v1/organizations/{org}/clients/{id}/overview` — `view_client_data` on a client in reach: link, profile, active goals, injuries, last 8 check-ins, progress series (`ProgressQuery`, 12 weeks), plan summary (`origin` of current plans).
- Mobile: role routing; `(coach)` layout with sidebar (Inicio, Clientes, Calendario, Biblioteca, Bloques, Mensajes, IA, Ajustes + logout) collapsing to a top bar + drawer under 768 px; Inicio; Clientes (list, status filter, search by name/email, invite sheet with code + link); ficha de cliente; Ajustes (owner: members role/remove, invitations list/create/revoke; others read-only); placeholders «Próximamente» for Calendario, Biblioteca, Bloques, Mensajes, IA.
- i18n `es`, light design system (NUTRI-010), `prefers-reduced-motion`; Jest + RSpec; API contract, vision, manual chapter + screenshots.

### Out of scope
- Editors (051/052), calendar screen (053), check-in review state (061), messages (060), org switcher (several orgs), email sending (059), assistant assignment UI.

## Closed decisions (defaults, provisional — AUTOPILOT.md)
- Routing: `user.role === 'coach'` → `/(coach)` (no profile/onboarding needed); athlete → current app. `(app)` redirects coaches to the panel; `(coach)` redirects athletes to `/plan`.
- Current organization = first of `user.memberships` (oldest); switcher out of scope. Role from that membership drives UI (owner-only settings actions; assistant sees no «Invitar»).
- "Check-in pendiente de revisar" = check-in of an active client in reach dated in the last 7 days (no review state until NUTRI-061).
- "Sesión omitida" = session of an active client in reach with date in the last 7 days before today and not completed (explicit "omitted" arrives with NUTRI-054).
- Alerts: `no_checkin` (active client, linked ≥ 14 days, no check-in in 14 days), `injury` (injury created in the last 7 days), `invitation_expired` (invited and expired). Lists capped at 20 items each, newest first.
- Overview of an `invited` link: 200 with `profile: null` and empty collections. Assistant reads (`read_only`).
- Breakpoint: ≥ 768 px fixed sidebar (≥ 1024 px expanded with labels); below, top bar + drawer.
- Copy invite: show code and link as selectable text (no new dependency).

## Expected behavior
- Normal: coach signs in on web → Inicio with counts and lists → Clientes → opens a client → sees profile, goal, injuries, diet/allergies, weight chart and last check-ins; invites by email or code-only and sees the code + link.
- Edge cases: no clients (empty states with CTA), invited client file (pending invitation card with code + revoke), assistant (no invite button, read-only), non-owner in Ajustes (read-only list).
- Failure: 404 → «Cliente no encontrado»; network error → i18n error + retry; 422 messages from backend shown as-is.

## Success criteria
- A coach enters the web, sees their clients, opens a file and invites a new one.
- RSpec (request + policy) and Jest (api + screens) green; contract, vision and manual updated; all text via i18n.

## Architectural impact
- Affected services: backend, mobile.
- Referenced decisions: pundit-scope-first-then-authorize, permission-matrix-single-poro, navigation-gate-fail-open, light-only-theme-mvp1.
- Requires a new decision?: maybe (role-based route groups in one Expo app).

## Verification without automated tests
### Manual flow
1. `bin/dev up -d`; `cd mobile && npx expo start --web --port 8081 --clear`.
2. Register/login as coach → lands on Inicio; Clientes → Invitar → code shown; open client file.
### What to check
- API: `/dashboard` and `/overview` 200 for owner/coach, 404 for another coach's client.
- UI: sidebar collapses under 768 px; no hardcoded text.

## Risks
- Role gate breaking athlete flow: keep athlete paths untouched, regression tests on `index` gate.
- Dashboard N+1: build with grouped queries scoped by the policy scope.
