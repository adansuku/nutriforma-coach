# Password reset: link to the app's web build, token created inside the job

## Context
Users (JWT, app) had no way to recover a password (NUTRI-033). Open questions: where the emailed link lands, which email provider to use, and how not to reveal which emails have an account.

## Decision
- The email links to `<APP_WEB_URL>/reset-password?token=…`, a route of the Expo app. The web build serves it in any browser and the same route is the native link `nutriforma://reset-password`.
- `POST /v1/auth/password` only enqueues `PasswordResetEmailJob` with the submitted email and always answers 202. The job finds the user, creates the token and delivers inline, in one transaction.
- Generic SMTP by ENV (NUTRI-059), no provider SDK.
- A reset rotates `jti`, which revokes every JWT; the panel cookie falls with the password salt.

## Alternatives
- **ERB page in the backend**: one more screen with another look, duplicating the app's. NUTRI-103 added one only for organization members who ask from `/admin` (`/admin/reset_password`), because coaches no longer use the app.
- **Only the native deep link**: mail clients strip custom schemes, and it fails without the app installed.
- **Looking up the user in the controller + `deliver_later`**: response time reveals the account, and the raw token is written to Redis.
- **Resend's HTTP API**: another dependency; its SMTP relay does the same job.

## Trade-offs
- The token travels in the query string. nginx does not log it and strips it from `Referer`, but kamal-proxy logs it: single use and 6 h limit the risk. Moving it to the URL fragment is the possible improvement.
- The user's row stays locked during the SMTP call.
- `APP_WEB_URL` must be right in production or the links break.
