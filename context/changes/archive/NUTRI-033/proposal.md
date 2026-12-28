# NUTRI-033: Password recovery

## Story
As an app user who forgot my password, I want to reset it by email, so that I don't lose my account.

## Goal
Request → email with a link → new password → sign in. All `User` accounts (athlete or coach). Email infrastructure (SMTP by ENV, letter_opener in dev, log without SMTP, `MAILER_FROM`) already exists from NUTRI-059.

## Scope
### In scope
- `POST` / `PUT /v1/auth/password`, reset email (es/en), the two app screens, devise `mailer_sender`, docs, manual.
### Out of scope
- `/admin` recovery form for coaches and «Mi cuenta» (NUTRI-103); `:confirmable`; social login; "password changed" email.

## API contract
- `POST /v1/auth/password` `{ "user": { "email" } }` → always `202 { "message" }`, neutral, same body for unknown, blank or malformed emails. Over the IP limit → `429 { "error" }`.
- `PUT /v1/auth/password` `{ "user": { "reset_password_token", "password" } }` → `204`, no JWT issued (the user signs in next).
  `422 { "error" }`: missing / unknown / used / expired token → one i18n message ("link not valid or expired, ask for a new one"); invalid password → its validation message, and the token stays usable.

## Closed decisions
- **Link**: `<APP_WEB_URL>/reset-password?token=<raw>`: the app's own web build, which also is the native route `nutriforma://reset-password`. Default `http://localhost:8081` when `APP_WEB_URL` is unset (dev/test; production always sets it in `deploy.yml`). No new backend web page.
- **Provider**: generic SMTP (already wired); any provider works, including Resend's SMTP relay.
- **No account enumeration**: the controller only enqueues a job with the submitted email; the job finds the user, creates the token and sends with `deliver_now`. The raw token never reaches Redis or the logs, and the job does not log its arguments.
- **Cooldown**: no new email when the user's last one is under 1 minute old. IP limit 10 requests / hour (provisional), using Rails `rate_limit`.
- **Expiry**: Devise's `reset_password_within` (6 h), stated in the email. Single use (Devise clears the token).
- **Sessions**: a successful reset rotates `jti`, so every issued JWT stops working. Panel cookie sessions already fall when the password changes (verified by a spec).
- Devise's default HTML password routes of `User` are dropped; only `POST` and `PUT` remain. Admin ones are untouched.
- `config.mailer_sender` uses the same `MAILER_FROM` default as `ApplicationMailer`.
- **App**: `/forgot-password` (email, prefilled from login; neutral confirmation) and `/reset-password` (new password + repeat, min 6; no token → explains and links to ask again; success → sign in). A signed-in session on the device is closed after a reset.

## Success criteria
- Request → email → change → login works with the new password and fails with the old one.
- Expired and reused tokens are rejected.
- `from` is no longer the Devise placeholder, for both Admin and User emails.
- RSpec, RuboCop, Brakeman, typecheck, lint, Jest and the web export are green.

## Architectural impact
- Affected services: backend, mobile. Migration: none (columns exist).
- Requires a new decision?: yes (link to the app's web build; enqueue by email).

## Risks
- Real delivery needs an SMTP account: reported in `needs`; without it production only logs the email.
