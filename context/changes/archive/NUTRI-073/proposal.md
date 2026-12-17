# NUTRI-073: Panel del entrenador en el backoffice `/admin` (acceso, navegación y clientes)

## Story
As a coach (owner/coach/assistant of an organization), I want to sign in to the web `/admin` with my app account and manage my clients there, so that all coach work lives in one desktop-first site shared with staff.

## Goal
`/admin` accepts staff (`Admin`) and organization members (`User` with a membership). Members get a role-based coach panel under `/admin/panel/…` (Inicio, Clientes + ficha + invitar, Ajustes, placeholders «Próximamente»), responsive down to 375 px, built with Hotwire over the existing service/query objects and Pundit policies.

## Context
Owner decision 2026-12-17 (`vision.md` §Dónde vive cada interfaz): coach screens move from the Expo app (NUTRI-050) to the backoffice. Data and logic already exist (`CoachDashboardQuery`, `ClientOverviewQuery`, `InviteClient`, `ManageCoachClient`, `InviteMember`, `ManageMembership`, policies). The Expo panel is removed in NUTRI-074, not here.

## Scope
### In scope
- Login `/admin/sign_in` (NUTRI-069 look): Admin first; else `User` + valid password + membership → cookie session in Warden scope `:coach` (no JWT); valid athlete without membership → i18n message «tu sitio es la app». Sign-out clears both scopes.
- Shell: one `backoffice` layout, nav by who is signed in. Staff nav unchanged. Coach nav: Inicio, Clientes, Calendario, Biblioteca, Bloques, Mensajes, IA, Ajustes; unbuilt ones → «Próximamente» page. Org switcher when >1 membership.
- Responsive shell: ≥1024 px sidebar with labels; 768–1023 icons only (with `title`/`aria-label`); <768 top bar + dropdown menu (Stimulus, `aria-expanded`, Esc closes). Applies to staff too (desktop unchanged).
- Screens: Inicio (counts, check-ins por revisar, sesiones no hechas, alertas); Clientes (search name/email, status filter, invite by email or code-only showing code + links, ficha: profile, goals, injuries, diet/allergies, weight, last check-ins, plans; invited → code/links/revoke; archive); Ajustes (members; owner: change role, remove, invite member, revoke invitation; others read-only).
- Stimulus set up via importmap (stimulus-rails already in Gemfile). Microanimations respect `prefers-reduced-motion`.
- i18n `es` (+ `en` keys where the backoffice already has them), request specs, manual `docs/manual/entrenador/` + screenshots from `/admin`.

### Out of scope
- Removing the Expo panel (NUTRI-074); editors/calendar (051–053); AI (055–058); messages (060); check-in review state (061); assistant assignment UI; remember-me for coach accounts.

## Closed decisions (defaults, provisional → AUTOPILOT.md)
- Routes: `namespace :panel, path: "admin/panel"`, module `Backoffice::Panel`, helpers `backoffice_panel_*`. Staff routes untouched.
- Warden scope `:coach` (not a Devise mapping, so devise-jwt never dispatches tokens): session stores `User.serialize_into_session` (id + salt) → password change invalidates it.
- Same email as Admin and User: Admin wins. Signing in with one type logs the other scope out.
- Active org: `session[:panel_organization_id]` if still a membership, else oldest membership. Switch = `PATCH /admin/panel/organization` (validated against memberships, else 404).
- A coach session hitting staff routes → redirected to `/admin/panel`; an admin hitting `/admin/panel` → redirected to `/admin`. No session → login.
- Out-of-reach/other-org record → 404 (`policy_scope(...).find`). Not allowed in own org (e.g. assistant invites, coach edits members) → 403 page (rendered, i18n), matching the API.
- Pundit `pundit_user` = the coach `User`; reuse `CoachClientPolicy`, `MembershipPolicy`, `InvitationPolicy`, `OrganizationPolicy` and `Organizations::PermissionMatrix` (no new matrix cells).
- Dashboard/alerts definitions = NUTRI-050's (`CoachDashboardQuery`). Today = `Time.zone.today` (app zone).
- Client list: all links in reach, default filter active + invited, server-side filter/search via GET params (Turbo Frame), no pagination (provisional).
- Remember-me checkbox is ignored for coach accounts (session cookie only).

## Expected behavior
- Normal: coach signs in → `/admin/panel` Inicio → Clientes → ficha; invites a client and sees the code/links; owner manages members in Ajustes.
- Edge cases: user in several orgs (switcher); assistant (no invite button, read-only ficha); non-owner in Ajustes (read-only); invited link ficha; no clients (empty states).
- Failure: wrong password → existing «Email o contraseña no válidos.» (422); athlete without membership → app message (422); another org's client → 404; service validation errors → shown inline (422).

## Expected output
Coach panel in `/admin/panel`, unchanged staff backoffice, request specs, updated manual chapter and `entrenador-*` screenshots.

## Success criteria
- A coach signs in at `/admin` with the app account and only sees their org's home, clients and settings; staff works as before.
- 375 px: Inicio, Clientes and ficha without horizontal scroll.
- RSpec, RuboCop, Brakeman green; all text via i18n (`es`); manual + screenshots updated.

## Architectural impact
- Affected services: backend (backoffice), tools/screenshots, docs.
- Referenced decisions: backoffice-erb-propio, pundit-scope-first-then-authorize, permission-matrix-single-poro, coach-panel-route-group-under-panel.
- Requires a new decision?: yes (coach web session in its own Warden scope on the admin login).

## Verification without automated tests
### Manual flow
1. `bin/dev up -d`; sign in at `http://localhost:5002/admin/sign_in` with a demo coach account → Inicio.
2. Clientes → search → ficha; Invitar → code; Ajustes; resize to 375/800/1280 px.
### What to check
- UI: no horizontal scroll at 375 px; menu opens/closes; staff login still lands on `/admin`.
- API: `/v1` JWT login unaffected.

## Risks
- Breaking staff auth: Admin path tried first, existing session specs kept green.
- Session confusion between scopes: logout clears both; regression specs for cross-scope redirects.
