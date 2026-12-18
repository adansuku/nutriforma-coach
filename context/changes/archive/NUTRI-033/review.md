# Review: NUTRI-033

Base `origin/master`, HEAD `4e04c90`.

## Pre-review checks
- `review-checks.sh`: exit 0. Its declared-files step does not work on macOS (`awk: syntax error`), so it was checked by hand: the three files of `tasks.md` are in the diff. The root has no lint/test scripts.
- Run by hand: RSpec 4498 examples, 0 failures · RuboCop clean · Brakeman 0 warnings · Jest 619 passed · `tsc` and `expo lint` clean.
- Not run: Playwright e2e (it writes to the development database) and the web export.

## Spec compliance
- [✓] Request → email → change → login with the new password only: `passwords_spec.rb`.
- [✓] Expired, reused and superseded tokens → 422 with one message; an invalid password keeps the token usable.
- [✓] Neutral 202: the controller never looks the account up (`passwords_controller.rb:20-24`). Also checked with an array body.
- [✓] Raw token not in Redis or info-level logs; only its digest is stored.
- [✓] All sessions fall: `jti` rotates in the same transaction (`reset_password.rb:20-26`); the panel cookie is covered by a spec.
- [✓] IP limit: production uses Solid Cache, whose `increment` keeps the first expiry (fixed window) and whose database `db:prepare` creates.
- [✓] `mailer_sender` no longer the placeholder; only POST and PUT are routed, Admin recovery untouched.
- [✓] App screens, invitation code kept through the detour, local session closed after a reset.

## Conventions
- See suggestion 1 (i18n). Otherwise no issues.

## Decisions
- No conflicts. `password-reset-link-to-app-web.md` matches the code.

## Risks
- Accepted and documented: kamal-proxy logs the query string with the token; the user's row is locked during the SMTP call; no real delivery without SMTP.
- Anyone can replace a victim's pending link by asking again (once a minute per account, 10/hour per IP). Inherent to the design; the newest link always works.

## Blockers
- None.

## Suggestions
1. **Mixed-language error** (`backend/app/services/reset_password.rb:22`, shown at `mobile/src/app/reset-password.tsx:72`): `User.human_attribute_name(:password)` is "Password" in `es`, so the API answers «Password no puede estar en blanco». Six spaces pass the app's length check and show it; over 128 characters does too. The missing translation predates the ticket (register has it), and `passwords_spec.rb` hides it by building the expected text with `human_attribute_name`. Fix: add `activerecord.attributes.user.password` in es/en.
2. **New link offered for a password error** (`mobile/src/app/reset-password.tsx:72`): `offerNewLink` is true for every 422, so a rejected password also shows «Pedir un enlace nuevo» although the link still works. Same inputs as 1.
3. **Email in the web URL** (`mobile/src/app/login.tsx:70-76`): on web, login opens `/forgot-password?email=…`. Reloading that page writes the address to the nginx access log (reproduced with this `nginx.conf`: `GET /forgot-password?email=ana%40x.com`), while the backend keeps it out of its logs. It also stays in the browser history. Fix: `access_log off` and the same `Referrer-Policy` for that route, or pass the email outside the URL.
4. **Exact-match nginx rule** (`mobile/nginx.conf:23`): `/reset-password/?token=…` and `/reset-password.html?token=…` are logged with the token (reproduced). The email never links to them, so this only matters if a client rewrites the URL.

## Verdict
✓ Ready for /nova-wrap
