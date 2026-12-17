# NUTRI-102: own 404 and 500 error pages under `/admin`

## Story
As a coach or staff member, I want a clear page when something is gone or out of reach, so that I never see a Rails trace or a blank page.

## Context
The backoffice answers 404 on purpose (scope first), but has no page for it: debug screen in dev, blank page in production.

## Scope
### In scope
- `rescue_from ActiveRecord::RecordNotFound` in both backoffice base controllers → 404 page inside the shell, styled like the coach 403.
- Catch-all under `/admin/*` (last routes): same page with a session, sign-in without one.
- Static `public/404.html`, `422.html`, `500.html` in Spanish with the brand identity.
- Request specs.

### Out of scope
- JSON API (`/v1`) errors, Sentry.

## Closed decisions
- Coach (or staff in support mode under `/admin/panel`) → panel 404 with the coach nav. Coach on an unknown `/admin/*` → panel 404.
- Staff outside support mode → staff 404 with the staff nav for any unknown `/admin/*`, including `/admin/panel/*`.
- The home button goes to the home of the area shown.
- In-app texts via i18n (`es` + `en`). Static pages cannot use i18n: Spanish literal text, self-contained (inline CSS, no asset pipeline).

## Expected behavior
- Normal: unknown or out-of-reach record → 404 page with menu, no trace, no SQL.
- Edge cases: any HTTP verb on an unknown URL → 404 (no CSRF 422); a support-mode 404 leaves no SupportEvent; non-HTML Accept still gets the HTML 404.
- Failure: any unhandled 500 → `public/500.html`.

## Success criteria
- With `consider_all_requests_local = false`: foreign/unknown client → panel 404; unknown `/admin` URL → own page; 500 → Spanish page with logo and home link.
- Gates green.

## Architectural impact
- Affected services: backend. Referenced decisions: pundit-scope-first-then-authorize, staff-support-mode-actor. New decision: no.

## Risks
- Catch-all swallowing real routes: it is declared last; existing request specs cover it.
