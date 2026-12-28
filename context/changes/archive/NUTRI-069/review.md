# Review: NUTRI-069

## Pre-review checks
- Gates in Docker: RSpec 2420 examples, 0 failures (98.49 %), RuboCop 539 files no offenses, Brakeman 0 warnings.
- Declared files vs diff checked by hand (macOS `review-checks.sh` false pass, see gotcha). Extra files beyond the plan, both justified bugs found while testing in a browser: `config/application.rb` (Rack::MethodOverride) and `backoffice/shared/_flash.html.erb` (ARIA roles); `application.css` (entrance animation, `.btn-primary` focus).

## Spec compliance
- [✓] `/admin/sign_in`, `/admin/password/new`, `/admin/password/edit` render with `layouts/backoffice_auth` (backoffice tokens, no rail) and Spanish texts; specs assert the English Devise defaults are absent.
- [✓] Reset e-mail in Spanish (scoped mailer view), asserted via `ActionMailer::Base.deliveries`.
- [✓] Wrong password re-renders with «Email o contraseña no válidos.», plain and Turbo submissions (`:turbo_stream` navigational format).
- [✓] `/v1/auth/login` still JSON (two specs); the layout method returns `nil` outside the admin scope.
- [✓] No hardcoded user-facing text in the new views; every string via `t(...)`; es + en keys.
- [✓] `prefers-reduced-motion` disables the entrance animation and press effect.
- [✓] Manual updated (`staff/acceso-e-inicio.md`), `staff-acceso` regenerated and `staff-recuperar-contrasena` added via `tools/screenshots/run.sh`.

## Security
- `Rack::MethodOverride` only overrides form-encoded POSTs; CSRF still applies (`protect_from_forgery with: :exception` in `WebController`); the JSON API needs a Bearer token a cross-site form cannot send.

## Notes (non-blocking)
- Dev `action_mailer.default_url_options` points to port 3000, not 5002 (pre-existing, mail config out of scope).

## Verdict
✓ ready to wrap.
