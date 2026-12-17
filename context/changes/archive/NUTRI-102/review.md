# Review: NUTRI-102

## Pre-review checks
- `review-checks.sh NUTRI-102 master` exited 0, but it is the known false pass on macOS
  (`context/gotchas/review-checks-false-pass-macos.md`): `awk` failed, so the declared-files check was
  skipped, and there are no root lint/test scripts.
- Verified by hand: every file under `Files to touch` and `New files` in `tasks.md` is in the diff.
- `spec/requests/backoffice` in the `web` container (`RAILS_ENV=test`): 607 examples, 0 failures.
- RuboCop on `app/controllers`, `config/routes.rb` and `spec/requests/backoffice`: no offenses.
- Not re-run in this review: the rest of the RSpec suite, Brakeman and bundle audit.

## Spec compliance
- [✓] Foreign or unknown client shows the panel 404 with the nav, no trace or SQL: `rescue_from` through
  `concerns/backoffice/not_found_page.rb`, covered for another organization, an unassigned assistant,
  a non-HTML `Accept` and support mode.
- [✓] Unknown `/admin` URL shows the own page, or the login without a session: the two last routes in
  `config/routes.rb` plus `panel_audience.rb`; coach, staff, support mode and signed out are covered,
  for all the verbs listed in the spec.
- [✓] A support-mode 404 leaves no `SupportEvent`.
- [✓] 500 shows a Spanish page with logo and home link: `public/500.html`, covered with detailed
  exceptions off. `404.html` and `422.html` are covered too.
- [✓] In-app texts are in `es` and `en`. The literal Spanish in the static pages is a deviation from the
  i18n rule that `proposal.md` states and justifies.
- [✓] The user manual is updated (coach and support mode), with its screenshot and `screens.json` entry.

## Conventions
- No issues. Code and comments are in English, no dead code or stray prints.
- The change to `spec/requests/backoffice/panel/base_spec.rb` (probe route moved out of `/admin`) is
  needed because a route appended under `/admin` now falls behind the catch-all. Its assertions are intact.

## Decisions
- No conflicts. `pundit-scope-first-then-authorize` (scope miss stays 404), `staff-support-mode-actor`
  (no audit on a failed write), `coach-web-session-warden-scope` (the `:coach` scope is only read, never
  authenticated) and `backoffice-erb-propio` are respected.

## Risks
- Catch-all swallowing real routes: it is declared last and a routing spec pins that order.
- Any future route under `/admin` added after those two lines would be unreachable; the comment and the
  routing spec cover it.
- `skip_forgery_protection` is limited to the two `ErrorsController` classes, which only render a 404.
- Safety net from `tasks.md`: revert the commit; there is no DB change.

## Blockers
- None.

## Suggestions
- Not verified in a browser: a `RecordNotFound` on a request made from a Turbo Frame (the block and recipe
  pickers) returns the full page without the matching frame, so Turbo would likely show "Content missing".
  Worth a manual check, outside this ticket's criteria.
- The static pages name `Barlow` but do not load it, so they normally render in the system font.
- The three static pages repeat the same inline CSS; a future brand change has to touch all three.

## Verdict
✓ Ready for /nova-wrap
