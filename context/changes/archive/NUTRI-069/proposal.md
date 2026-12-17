# NUTRI-069: Admin sign-in styled and in Spanish

Classification: **quick-fix** (views + locale + specs, no data or auth changes).

## Story
As staff, coach or organization member, I want `/admin/sign_in` to look like the backoffice and speak Spanish, so that the first screen of the panel is consistent with the rest of it.

## Goal
Devise HTML screens for `Admin` (sign in, forgot password, reset password, reset e-mail) use the backoffice visual system and every text comes from the `es` locale.

## Scope
### In scope
- Scoped Devise views for `admins` (`config.scoped_views = true`): `admins/sessions/new`, `admins/passwords/new`, `admins/passwords/edit`, `admins/shared/_links`, `admins/shared/_error_messages`, `admins/mailer/reset_password_instructions`.
- A logged-out layout `layouts/backoffice_auth` (same head/tokens as `backoffice`, no rail, centered card, flash).
- `WebController` picks that layout for Devise controllers of the `admin` scope.
- Own Devise view keys in `devise.es.yml` (+ `devise.en.yml`), `activerecord.attributes.admin.*` labels.
- Request specs for sign-in page, failed login, forgot-password and reset-password pages (Spanish, no Devise English defaults).
- User manual: `staff-acceso` screenshot regenerated + `docs/manual/staff/acceso-e-inicio.md` text.

### Out of scope
- JWT API auth (`/v1/auth`), the athlete app, SMTP delivery config, new Devise modules.

## Closed decisions
- Own locale keys instead of the `devise-i18n` gem: one less dependency, the repo already keeps `devise.es.yml`.
- Scoped views (`app/views/admins/`) instead of generic `app/views/devise/`: only the admin scope renders HTML; keeps users' JSON flow untouched.
- Dedicated auth layout rather than the main `backoffice` layout: the rail needs `current_admin` and would leak navigation to anonymous visitors.

## Success criteria
- `GET /admin/sign_in` → 200, layout with backoffice tokens, Spanish texts («Iniciar sesión», «Recordarme», «¿Has olvidado tu contraseña?»), no «Log in»/«Remember me»/«Forgot your password?».
- Wrong password re-renders with the Spanish failure flash.
- `/admin/password/new` and `/admin/password/edit?reset_password_token=…` in Spanish with the same layout.
- RSpec, RuboCop, Brakeman green.

## Architectural impact
- Affected services: backend (backoffice)
- Requires a new decision?: no
