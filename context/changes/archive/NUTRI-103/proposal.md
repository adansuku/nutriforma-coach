# NUTRI-103: Coach's password and own account on the web

## Story
As an organization member working in `/admin`, I want to recover my password and manage my account there, so that I don't depend on the athlete app or on staff.

## Goal
`/admin/password/new` works for both account types; members get «Mi cuenta»; the owner renames the organization; the web sign-ups record the GDPR consent.

## Scope
### In scope
- Neutral recovery for `Admin` and members, web page to set a member's new password.
- «Mi cuenta» (`/admin/panel/account`): name, email, password, consent date, data export.
- Organization rename in Ajustes. Consent in `/admin/sign_up` and `/admin/invitations/:token`.
- Coach manual + screenshots.
### Out of scope
- Email provider and base templates (NUTRI-033), account deletion (NUTRI-034), email verification, an account screen for staff, the athlete's email link (still the app's web, `password-reset-link-to-app-web.md`).

## Closed decisions
### Recovery
- `POST /admin/password` (`admin[email]`) always answers the same 303 to `/admin/sign_in` with one neutral notice; unknown, malformed, blank and athlete-only emails included. The lookup runs in a job (`BackofficePasswordResetEmailJob`), as in NUTRI-033: `Admin` first, else `User` with ≥1 membership. Same 1-minute cooldown per account and 10/hour per IP (429 page with the form). Raw token never in Redis or logs.
- Staff keep Devise's email and `/admin/password/edit`. Members get `PasswordResetMailer#panel_reset_link` → `/admin/reset_password?token=…`.
- `GET|PUT /admin/reset_password` (`Admins::MemberPasswordsController`, `reset_password[token, password, password_confirmation]`) over `ResetPassword` (rotates `jti`). Unusable token → 410 page with a link to ask for a new one. Success → 303 to sign-in with a notice, no automatic sign-in.
### «Mi cuenta» (members only; staff in support mode are redirected to the panel home, as in notification preferences)
- `GET|PATCH /admin/panel/account` (`account[name, email, current_password]`): name required; changing the email needs the current password (it would otherwise let a borrowed session take the account over).
- `PATCH /admin/panel/account/password` (`account_password[current_password, password, password_confirmation]`): errors on the field; rotates `jti`, closes other web sessions (password salt) and keeps this one, renewed.
- `GET /admin/panel/account/export`: JSON attachment from `ExportUserData`. A coach account can't reach the app's privacy screen (it redirects to `/coach-web`), so the service is linked here. Account deletion is only explained: contact in the privacy policy, and hand over the organization first.
- `consented_at`: date, or «no consta» when null.
- The account block of the menu links here (not in support mode).
### Organization
- `PATCH /admin/panel/settings` (`organization[name]`), `OrganizationPolicy#update?`: owner (and support mode, audited); others don't see the form and get 403.
### Consent
- Required checkbox, server-side, with a link to `privacy_policy_url` (`PRIVACY_POLICY_URL`, default `https://nutriforma.app/privacy`). Saved as `users.consented_at` in the same transaction as the account.
- An existing account accepting an invitation sees the checkbox only when its `consented_at` is null; then it is required and saved with the acceptance.

## Success criteria
- A coach asks for the link, receives it and signs in with the new password; the old one fails.
- Same response for existing and unknown emails.
- A member changes name and password; a wrong current password shows on its field.
- The owner renames the organization and the menu shows it; coach and assistant: no form, 403.
- Neither sign-up creates anything without the consent; with it, `consented_at` is set.
- Text via i18n (es, en); RSpec, RuboCop and Brakeman green.

## Architectural impact
- Affected services: backend. No migration. No `/v1` change.
- Referenced decisions: `coach-web-session-warden-scope`, `password-reset-link-to-app-web`, `staff-support-mode-actor`, `permission-matrix-single-poro`.
- Requires a new decision?: no (extends `password-reset-link-to-app-web`, which foresaw this page).

## Risks
- The support bar is `data-turbo-permanent` with the organization's id: its id must change with the name.
- A refused rename must not show the invalid name in the menu.
- Null bytes in passwords or emails make bcrypt / PostgreSQL raise: treat them as invalid.
