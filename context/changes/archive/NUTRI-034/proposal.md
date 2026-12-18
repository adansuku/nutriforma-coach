# NUTRI-034 — GDPR: delete account, export data, consent (spec)

Type: feature (backend + mobile). Source: `tasks/NUTRI-034-gdpr-cuenta-datos.md`.

## API contract (English; documented in docs/03-api/contrato-api.md)
- `POST /v1/auth/register`: `user[consent]` must be `true` (422 otherwise, i18n error). Sets `users.consented_at`.
  Optional `user[disclaimer_version]` (int) + `user[disclaimer_accepted_at]` (ISO8601) record the medical notice acceptance.
- `PUT /v1/users/me/disclaimer` `{ version, accepted_at }` -> 200 user; syncs the acceptance stored locally by NUTRI-035.
- `UserSerializer` adds `consented_at`, `disclaimer_version`, `disclaimer_accepted_at` (nullable).
- `GET /v1/users/me/export` -> 200 JSON `{ exported_at, user, profile (+injuries, goals, phases), training_plans (sessions/exercises),
  nutrition_plans (meals), checkins, measurements, substitutions, completions, session_feedbacks, memberships, coach_links }`.
  Never includes password hash, jti, tokens.
- `DELETE /v1/users/me` body `{ password }` -> 204, hard delete with cascade. Wrong/missing password -> 422 `{error}`.
  Refused (422, i18n) while the user is the last owner of an organization (they must hand over/close it first).
  Replaces the Devise `DELETE /v1/auth/register` guard (that route keeps its guard).
- Migration additive: `users.consented_at`, `users.disclaimer_version`, `users.disclaimer_accepted_at` (all nullable).
- Every association of User (and of dependents) must be destroyed/deleted/nullified, verified by a spec that checks all FKs to users
  and, after deletion, that no table keeps rows for the user.

## App
- Register: mandatory consent checkbox linking to `LEGAL_URLS.privacy`; sends `consent: true` and the locally stored acceptance if any.
- After login, if local acceptance exists and the backend has none, sync it via `PUT /v1/users/me/disclaimer`; `saveAcceptance` also pushes it.
- Screen "Privacidad y datos" (Profile -> Aviso legal y privacidad area): export (JSON shared/downloaded) and delete account (irreversible confirm with password), then sign out.
- i18n es; Jest tests; manual page + screenshots.

## Decisions
See AUTOPILOT.md section NUTRI-034.
