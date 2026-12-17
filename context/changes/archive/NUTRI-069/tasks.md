# Plan + tasks: NUTRI-069

## Strategy
Locale keys first, then layout + scoped views, then request specs, then gates and the manual screenshot.

## Files to touch
- `backend/config/initializers/devise.rb`: `scoped_views = true`
- `backend/app/controllers/web_controller.rb`: auth layout for admin Devise screens
- `backend/app/views/layouts/backoffice_auth.html.erb` (new)
- `backend/app/views/admins/{sessions,passwords,shared,mailer}/*` (new)
- `backend/config/locales/devise.{es,en}.yml`, `es.yml`/`en.yml` (admin attribute labels)
- `backend/spec/requests/backoffice/session_spec.rb` (+ password pages)
- `tools/screenshots` output `docs/manual/img/...staff-acceso*`, `docs/manual/staff/acceso-e-inicio.md`

## Safety net
- Reversibility: revert the PR (no migrations).
- What can break: admin login/logout redirects, users' JWT sessions (must stay JSON).

## Tasks
- [x] 1. Locale keys + scoped views + auth layout + layout selection — backend/ (ui-engineer)
- [x] 2. Request specs (sign-in, failed login, forgot/reset password, API login unaffected) — backend/spec
- [x] 3. Gates: RSpec, RuboCop, Brakeman (test-engineer)
- [x] 4. Manual: regenerate `staff-acceso` screenshot, update chapter (docs-writer)
