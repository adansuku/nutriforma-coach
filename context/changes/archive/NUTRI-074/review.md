# Review: NUTRI-074

## Pre-review checks
`bash novaspec/guardrails/review-checks.sh NUTRI-074 master` → exit 0.
- ✓ Diff non-empty.
- ℹ︎ Declared-files check skipped: the script's `awk` uses the gawk-only 3-arg `match()`, which macOS BSD awk rejects (syntax error), so it fell back to "no Files to touch section". Checked by hand below.
- ℹ︎ No root `package.json` → lint/test skipped by the script. Ran the gates per service instead (below).

Gates run by the reviewer:
- mobile: `npm run typecheck` clean, `npm run lint` clean, `jest --ci` 47 suites / 331 tests pass, `npx expo export --platform web` OK (routes include `coach-web`, no `/panel` and no `coach-panel` string in the bundle).
- backend (Docker, `RAILS_ENV=test`): full RSpec 2581 examples, 0 failures (line coverage 98.54 %). RuboCop: 568 files, no offenses. Brakeman: no warnings.
- AC grep `grep -rn "coach-panel\|(coach)\|/panel" mobile/src` → no matches.

## Spec compliance
- [✓] `src/app/(coach)/`, `src/features/coach-panel/` (+ tests), `src/api/{clients,organizations,dashboard}.ts` (+ tests) are deleted. All `panel.*` i18n keys are gone. The `UserMembership`/`MembershipRole` types are dropped, and no remaining code uses them.
- [✓] Role routing: `index.tsx` and `(app)/_layout.tsx` send `role === 'coach'` to `/coach-web`. The root `_layout.tsx` registers `coach-web` instead of `(coach)`. `onboarding.tsx` also redirects coaches, and all its hooks run before the early return. Coverage: `src/auth/routing.test.tsx` (12 cases, athlete paths unchanged) plus the onboarding test.
- [✓] Coach notice `/coach-web` (`mobile/src/app/coach-web.tsx`, `mobile/src/features/coach-web/coach-web-screen.tsx`): it has the title «Tu panel de entrenador está en la web», a body, the selectable address `${API_BASE}/admin` (`API_BASE` has no `/v1`, so the URL is correct), an «Abrir el panel web» button that calls `Linking.openURL` (a rejection is caught and ignored), and «Cerrar sesión» → `/welcome`. Guest → `/login`, athlete → `/`. The `leaving` flag stops the guest guard from sending the user to `/login` during sign-out. All copy goes through `t('coachweb.*')`. Lowercase is consistent with `mealtimes.*`. The proposal says `coachWeb.*`, which is a cosmetic difference only. There are 8 tests.
- [✓] Athlete side untouched: «Tu entrenador», `join/[code]`, `features/coach/`. The only changes there are renames of local variables named `coach` → `coachLink`/`link`, so the AC grep passes. Behaviour is unchanged.
- [✓] Backend: `V1::OrganizationDashboardsController`, `V1::ClientOverviewsController`, their routes, `CoachDashboardSerializer`, `ClientOverviewSerializer` and the two request specs are removed. `CoachDashboardQuery`, `ClientOverviewQuery`, `CoachDashboard::AlertsQuery`, `CoachClientPolicy#overview?` and `CoachClientSerializer.client_name` stay, and the backoffice still uses them. The coverage the deleted request specs gave is moved to the new `spec/queries/{coach_dashboard,client_overview}_query_spec.rb`, plus a backoffice spec for the owner viewing another coach's client file. `spec/requests/v1/removed_coach_panel_endpoints_spec.rb` asserts that both old paths return 404. There are no DB changes.
- [✓] Docs: contract §14 is replaced by a removal note that points to `/admin/panel` and keeps the rules still in force. The permission table and the `role` note are updated. `vision.md` describes the `/admin` panel and the coach notice. `stack-tecnologico.md`, `context/services/{mobile,backend}.md` and the supersede note in `coach-web-session-warden-scope.md` are updated. The manual (`entrenador/README.md`, `entrenador/panel.md`) has no app-panel content and describes the notice in text.
- [✓] `tools/screenshots/screens.json` contains no app `/panel` screens; every `/panel` path is `/admin/panel`. It is not in the diff because it needed no change.
- [~] There is no screenshot of the coach notice, although the proposal and tasks list one («+ a capture for the coach notice screen», and task 6 is ticked). This is intentional: the screenshot tool cannot render a client-app screen with a coach account, and the manual documents the notice in text. Not a blocker.

## Conventions
- Code and comments are in English, and user-facing text goes through i18n (mobile `t()`). The backend locale changes are comment-only.
- No dead code was found. Nothing imports the deleted modules (typecheck and export are clean). Leftover backend references are comments only, and they were updated.
- `Button` gains an optional `accessibilityHint` prop with its own test. It is a small additive change used by the notice.

## Decisions
- No conflicts. `coach-panel-route-group-under-panel.md` is already archived. `coach-web-session-warden-scope.md` now says the `(coach)` group "se borró en NUTRI-074". `api-base-hosturi-over-platform.md` is respected: the URL is built from `API_BASE`. `navigation-gate-fail-open.md` is respected: an unknown profile still goes to the app, and a test covers it.

## Risks
- Low. API clients outside the app that call `GET /v1/organizations/:id/dashboard` or `…/clients/:id/overview` now get 404. The only known consumer was the deleted Expo panel.
- The `/admin` link opens the backoffice sign-in on the same host as the API. In production that host must serve `/admin` publicly, which is already true for NUTRI-073.
- Safety net: revert the PR (no DB change). The characterization tests for athlete routing and the backoffice specs are green.

## Blockers
- None.

## Suggestions
- Record in `AUTOPILOT.md`, at wrap time, that the coach notice has no screenshot (🟡, described in text) and why. Also adjust task 6 in `tasks.md`: it is ticked, but the capture was not done.
- Outside this ticket's scope: `novaspec/guardrails/review-checks.sh` uses gawk's `match(..., m)`. With macOS awk the declared-files check silently skips. Consider a portable `grep -oE`/`sed` extraction.

## Verdict
✓ Ready for /nova-wrap
