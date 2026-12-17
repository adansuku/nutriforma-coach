# Review: NUTRI-073

## Pre-review checks
`bash novaspec/guardrails/review-checks.sh NUTRI-073 master` → EXIT 0, but it is a **false pass on macOS**
(`context/gotchas/review-checks-false-pass-macos.md`): BSD `awk` fails (`illegal statement`) and the
declared-files check is silently skipped; no root `npm` lint/test. Verified by hand instead:

- Declared files vs `git diff master...HEAD`: every file in `## Files to touch` / `## New files` is in the
  diff **except `backend/app/views/admins/sessions/new.html.erb`** (unchanged). Not a gap: the athlete
  message is set as `flash.now[:alert]` in `Admins::SessionsController#render_app_only_account` and the
  existing login view/layout already renders the flash (covered by `coach_session_spec.rb:46-69`).
- Gates run in the dev container: `rspec spec/requests/backoffice spec/config` → 276 examples, 0 failures;
  RuboCop on controllers/helpers/queries/config/specs → no offenses; Brakeman → 0 warnings;
  `node --test tools/screenshots/test` → 19/19; `node tools/screenshots/check-manual.mjs` → OK (20 chapters, 70 images).

## Spec compliance
- [✓] Dual login at `/admin/sign_in`: Admin first via Devise, then `User` + valid password + membership → Warden `:coach` (`admins/sessions_controller.rb:19-30`); athlete without membership → i18n `backoffice.auth.app_only_account` with 422; wrong password/unknown email keep Devise's message.
- [✓] Scope separation: `:coach` is not a Devise mapping, read only with `warden.user(:coach)` (`web_controller.rb:30-35`); serializer stores id + salt (`warden_coach_scope.rb`) so a password change ends the session; never dispatches a JWT nor authenticates `/v1` (specs `coach_session_spec.rb:38,218`, `access_spec.rb:97`).
- [✓] Session fixation: `warden.set_user` renews the session id and `expire_data_after_sign_in!` is called (`sessions_controller.rb:53-58`); regression spec `access_spec.rb:69`. Signing in with one account type logs the other scope out; sign-out clears both (`destroy` + `all_signed_out?`).
- [✓] Cross-scope redirects: coach on staff routes → `/admin/panel` (`backoffice/base_controller.rb:87-92`), admin on panel → `/admin`, anonymous → login; root routes by account type.
- [✓] Authorization: every panel action calls `authorize` (`after_action :verify_authorized` in `panel/base_controller.rb:124`); records looked up through `policy_scope(...)`/`current_organization.*` first → 404 for other orgs/out of reach; denied actions in own org → rendered i18n 403 page. Reuses `CoachClientPolicy`, `MembershipPolicy`, `InvitationPolicy`, `OrganizationPolicy`, no new matrix cells. Org switch validated against the user's organizations (404 otherwise).
- [✓] Shell: one `backoffice` layout, nav by `backoffice_area` (`nav_helper.rb`); staff nav items unchanged; coach nav with Inicio, Clientes, 5 «Próximamente» sections, Ajustes; org switcher only with >1 membership.
- [✓] Responsive: ≥1024 sidebar with labels, 768–1023 icons only with `title` + `aria-label`, <768 top bar + disclosure menu (`menu_controller.js`: `aria-expanded`, `aria-controls`, open/close label, Esc returns focus to the button, click outside and Turbo navigation close it).
- [✓] Screens: Inicio over `CoachDashboardQuery`; Clientes (search name/email/invitation email, status filter in a Turbo Frame, invite by email or code-only with code + links + copy, ficha via `ClientOverviewQuery`, revoke/archive); Ajustes (owner: role change, remove, invite, revoke; others read-only).
- [✓] Stimulus via importmap (stimulus-rails pins); microanimations disabled under `prefers-reduced-motion` (`application.css` two reduce blocks; `motion-safe:` utilities in settings partials).
- [✓] i18n: no hardcoded user-facing text found in `views/backoffice/panel`, `layouts/backoffice*`, new controllers/helpers/JS (copy labels come from data values); `es`/`en` key parity and literal-key existence enforced by `spec/config/backoffice_panel_i18n_spec.rb`, plus `raise_on_missing_translations` in test.
- [✓] Manual `docs/manual/entrenador/*` rewritten for `/admin`, `entrenador-*` screenshots regenerated from `tools/screenshots` (desktop + mobile), vision/esquema/contrato touched.
- [✓] No N+1 on list pages: clients list `includes(:coach, :client)` (`coach_clients_query.rb:15`), settings `memberships.includes(:user)`, dashboard reuses NUTRI-050 queries (`active_links` with `includes(:client)`), `coach_memberships` with `includes(:organization)`.

## Conventions
- Thin controllers over existing services/queries; one new query object (`CoachClientsQuery`) with sanitized `ILIKE`; comments in English; Conventional structure consistent with `Backoffice::*`.
- Minor: `panel/base_controller.rb:136` redirects to the literal `"/admin"` instead of `backoffice_dashboard_path` (what `root_controller.rb` uses).

## Decisions
- No unjustified conflicts.
- `coach-web-session-warden-scope.md` (new) is followed exactly.
- `pundit-scope-first-then-authorize.md` respected (scope → 404, authorize → 403).
- `permission-matrix-single-poro.md` respected (no new cells; `manage_members?` via `InvitationPolicy`).
- `coach-panel-route-group-under-panel.md` is still live and says the coach panel lives in Expo and lists a Rails/Hotwire coach frontend as a discarded alternative. This change contradicts it, but **with justification**: owner decision of 2026-12-17 recorded in `CLAUDE.md` and `vision.md` §Dónde vive cada interfaz; the Expo panel is removed in NUTRI-074. Not a blocker, but the decision should be marked superseded (see Suggestions).
- `backoffice-erb-propio.md` asked to revisit if the coach panel grows into the backoffice: the new decision covers it.

## Risks
- Staff regressions: staff nav items and desktop look kept; mobile staff nav changes from horizontal scroll to the top bar menu (intended). Existing staff session/root/screens specs are green.
- The coach login checks the password with `valid_password?` only, outside Devise's `valid_for_authentication?`. Equivalent today (`User` has no `:lockable`/`:confirmable`), but if those modules are added later the coach path would bypass them.
- Same email in `Admin` and `User`: "Admin wins" only when the Admin password matches; with the User's password the person enters as coach. Consistent with the decision text, worth knowing.
- Safety net from `tasks.md` implemented (additive, no migrations, characterization specs green).

## Blockers
- None.

## Suggestions
- Mark `context/decisions/coach-panel-route-group-under-panel.md` as superseded by the 2026-12-17 owner decision and `coach-web-session-warden-scope.md` (or archive it in NUTRI-074 together with the Expo panel), so the live decision set does not contradict the code.
- `backend/app/controllers/backoffice/panel/base_controller.rb:136`: use `backoffice_dashboard_path` instead of `"/admin"`.
- `backend/app/views/layouts/backoffice/_account.html.erb:299,305,314`: `users.name` is nullable; fall back to the email (as `SettingsScreen#member_display_name` does) so the rail/menu never shows an empty name or «Sesión iniciada como  · Rol».
- `backend/app/controllers/admins/sessions_controller.rb:47-50`: add a comment (or call `user.valid_for_authentication? { ... }`) so a future `:lockable` on `User` is not silently bypassed by the coach login.
- `vision.md` says provisional values are recorded in `AUTOPILOT.md`, which has no NUTRI-073 entry yet: add it at wrap.
- Update `tasks/README.md` and move the ticket to `tasks/done/` at wrap (per `CLAUDE.md`).

## Verdict
✓ Ready for /nova-wrap
