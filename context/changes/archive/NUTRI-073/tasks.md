# Plan + tasks: NUTRI-073

## Strategy
First the access layer and shell (login for both account types, Warden `:coach` scope, `Backoffice::Panel::BaseController`, routes, role-based responsive nav, Stimulus). Then the screens in parallel (Inicio + Clientes; Ajustes) on top of the base controller, reusing queries/services/policies. Then a test audit, gates, manual and screenshots.

## Files to touch
- `backend/config/routes.rb`: custom admin sessions controller; `panel` namespace under `/admin/panel`.
- `backend/app/controllers/web_controller.rb`, `root_controller.rb`, `backoffice/base_controller.rb`: coach session awareness and cross-scope redirects.
- `backend/app/views/layouts/backoffice.html.erb`, `layouts/backoffice/_rail.html.erb`: responsive shell, nav by role.
- `backend/app/views/admins/sessions/new.html.erb`: error messages for athlete without membership.
- `backend/config/importmap.rb`, `app/javascript/application.js`: Stimulus.
- `backend/config/locales/es.yml`, `en.yml`: `backoffice.panel.*`, `backoffice.rail.*`, auth messages.
- `tools/screenshots/screens.json` (+ accounts/capture if needed), `docs/manual/entrenador/*`, `docs/manual/img/entrenador-*`.
- `docs/11-plataforma-entrenador/vision.md`, `docs/02-datos/esquema-bd.md` (panel section) if they describe the panel.

## New files
- `backend/app/controllers/admins/sessions_controller.rb`: dual login + sign-out of both scopes.
- `backend/config/initializers/warden_coach_scope.rb`: serializers for scope `:coach`.
- `backend/app/controllers/backoffice/panel/*`: base, dashboard, clients, client invitations, settings (memberships, invitations), organization switch, coming soon.
- `backend/app/views/backoffice/panel/**`, `layouts/backoffice/_coach_nav.html.erb` (or equivalent).
- `backend/app/javascript/controllers/*`: menu toggle, org switcher auto-submit, copy-to-clipboard.
- `backend/spec/requests/backoffice/panel/*_spec.rb`, `spec/requests/backoffice/coach_session_spec.rb`.

## Safety net
- Reversibility: additive (no migrations); panel routes are new; staff routes unchanged.
- What can break: staff login/logout, staff layout on mobile widths, `/v1` JWT auth.
- Rollback plan: revert the PR; no data changes.

## Characterization tests (or verification)
- [x] Existing `spec/requests/backoffice/session_spec.rb`, `root_spec.rb`, `screens_spec.rb` stay green (staff behavior).
- [x] `/v1/auth/login` specs stay green (JWT untouched).

## Tasks (15–60 min)
- [x] 1. Dual login + Warden `:coach` scope + sign-out both scopes + athlete-without-membership message — `admins/sessions_controller.rb`, initializer, routes, `web_controller.rb`, `root_controller.rb`, `backoffice/base_controller.rb`, session view, locales, specs.
- [x] 2. `Backoffice::Panel::BaseController` (current coach, active org, switcher, 404/403 handling, pundit_user) + routes + org switch + «Próximamente» pages — controllers, views, specs.
- [x] 3. Responsive shell + role-based nav + Stimulus setup (menu, switcher) — layout, rail partials, importmap, JS controllers.
- [x] 4. Inicio (dashboard) — controller, view, spec.
- [x] 5. Clientes: list with search/filter (Turbo Frame), invite (email or code-only, code + links + copy), ficha (active/invited/archived), revoke/archive — controllers, views, specs.
- [x] 6. Ajustes: members (role change, remove), invitations (create, revoke) owner-only, read-only for others — controllers, views, specs.
- [x] 7. Test audit vs acceptance criteria + permission matrix; full gates (RSpec, RuboCop, Brakeman).
- [x] 8. Manual `docs/manual/entrenador/` + `tools/screenshots` against `/admin` as coach (desktop + mobile); vision/docs touch-ups.
