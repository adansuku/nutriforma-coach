# Review: NUTRI-050

Branch `feature/NUTRI-050-panel-entrenador-shell` vs `master` (5 commits + uncommitted checkbox edit in `tasks.md`).

## Pre-review checks
- `novaspec/guardrails/review-checks.sh`: diff non-empty ✓. The declared-files check hits a macOS `awk` syntax error and is skipped (tooling limitation, not a blocker). Every file listed under `## Files to touch` / `## New files` was checked by hand and is in the diff.
- Re-run during this review:
  - RSpec `organization_dashboard_spec`, `client_overview_spec`, `client_reach_spec`, `coach_client_policy_spec`: 92 examples, 0 failures.
  - RuboCop on the changed backend files (53): no offenses.
  - Jest `src/features/coach-panel` + `src/api/{clients,organizations}.test.ts`: 9 suites, 94 tests, all pass.
  - `tsc --noEmit`: clean. ESLint on the panel, the `(coach)` routes and the new API modules: clean.

## Spec compliance
- [✓] `GET /organizations/{org}/dashboard`: counts (active/invited, never archived), `pending_checkins` (today-6..today), `skipped_sessions` (today-7..today-1, not completed), `alerts` (`no_checkin` ≥14 d, `injury` 7 d, `invitation_expired`), newest first, max 20 each. "Today" comes from `X-Time-Zone` (`Time.zone.today` inside `BaseController`'s `Time.use_zone`, covered by a spec). Matches `api.md`.
- [✓] `GET /organizations/{org}/clients/{id}/overview`: scope first with `policy_scope` (`view_clients`, so out of reach → 404), then `authorize :overview?` (`view_client_data`). Returns link, profile, active goals, injuries, last 8 check-ins, 12-week progress and plan summaries. An invited or archived link gets `profile: null` and empty collections, so an unlinked client's data stays hidden.
- [✓] Role routing: entry gate `index.tsx` sends coach → `/panel`. `(app)/_layout` redirects coaches before the profile check, and `(coach)/_layout` sends athletes → `/plan` and guests → `/login`. The athlete path is unchanged, with regression tests in `routing.test.tsx`.
- [✓] Shell: sidebar with labels at ≥1024 px, icon rail at 768–1023 px, top bar + drawer below 768 px. Escape closes the drawer. Reduced motion is respected (`useReducedMotion` on the drawer and the invite modal). The «Próximamente» placeholders are in place for Calendario, Biblioteca, Bloques, Mensajes and IA.
- [✓] Clientes: list (all statuses loaded once, filtered on the client), status chips, search by name/email, and an invite sheet that shows the code, app link and web link as selectable text. Assistants don't get «Invitar».
- [✓] Ficha: profile, goal, injuries, diet/allergies, weight chart, check-ins and plans. An invited link shows a pending card with the code and «Revocar». 404 shows «Cliente no encontrado», a network error shows retry, and a 422 shows the backend message.
- [✓] Ajustes: the owner manages member roles, removal and invitations (list/create/revoke). Other roles get a read-only list.
- [✓] Docs: API contract §14 (`docs/03-api/contrato-api.md:1926`, `:1967`), vision notes, coach manual chapter + 9 screenshots via `screens.json`, `context/services/{backend,mobile}.md`.

## Conventions
- Thin controllers, query objects (`CoachDashboardQuery`, `CoachDashboard::AlertsQuery`, `ClientOverviewQuery`) and serializers that reuse the athlete-side ones. Code and comments are in English.
- No new backend i18n keys are needed (only the existing 401/404 errors). All mobile UI text goes through `t()` with typed keys. The dynamic keys (`panel.role.*`, `panel.status.*`) all exist in `es.ts`.
- N+1: the dashboard runs a fixed number of grouped queries. `active_links` preloads `:client`, so each row's client name is read without extra queries. Overview preloads `:coach, :client, :coach_client_assistants`.
- Minor nits (non-blocking):
  - `mobile/src/features/coach-panel/panel-shell.tsx:40` and `:172`: the brand mark letter `N` is a literal in JSX. It is a logo glyph, not copy, but it bypasses i18n.
  - `mobile/src/features/coach-panel/invite-client-sheet.tsx:31-32`: three translated sentences are joined with `' '`. Word order between sentences is fixed in code. A single interpolated key, or `joinParts`, would be more i18n-friendly.
  - `mobile/src/features/coach-panel/client-file-screen.tsx:338`: `ORIGIN_KEYS` covers `engine` and `coach` only. Any other origin falls back to the raw value, so the backend's reserved `ai` would show as the literal text `ai`.
  - `mobile/src/features/coach-panel/format.ts`: `injuryAreaLabel` reads `INJURY_AREAS`, whose labels are hardcoded Spanish in `constants/profile-options.ts`. This is pre-existing debt, reused here rather than introduced.

## Decisions
- `pundit-scope-first-then-authorize`: respected in both controllers. Organizations come from `current_user.organizations.find` (non-member → 404). The overview link comes from `policy_scope(...).find` (out of reach → 404). `authorize` runs after that, and `verify_authorized` is on both actions.
- `permission-matrix-single-poro`: respected. No matrix cell changed. `ClientReach` now gives `:read_only` the same reach as `:assigned`. Checked against the matrix: `:read_only` appears only in `view_client_data` (assistant), and `ClientReach` serves only read checks for it. No write action (`assign_plans`, `reassign_clients`) can reach it, so there is no privilege escalation. `client_reach_spec` covers it.
- `navigation-gate-fail-open`: unaffected. The coach branch runs before the `hasProfile` check, and an unknown profile still opens the app.
- `light-only-theme-mvp1`: respected (`useColors()`, light tokens).
- `plan-calendar-in-backend-tz-header`: respected. "Today" comes from the request zone, and `local_date` converts timestamps in that zone.
- `client-invitation-is-the-link-row`: respected. Invited links are `coach_clients` rows, and expired invitations are read from the same table.
- No conflicts.

## Risks
- Permission leaks across coaches and organizations: none found. The dashboard is built from `policy_scope(organization.coach_clients)`, so every list (check-ins, sessions, injuries, expired invitations) starts from links in reach. Specs cover owner/coach/assistant reach, another organization's owner, a non-member, the athlete, and a client of another organization requested through this one.
- Date windows: they match the contract (check-ins today-6..today; sessions today-7..today-1; `no_checkin` cutoff `last_on <= today-14` with acceptance `<= today-14`; injuries from `(today-6).beginning_of_day` in the request zone).
- Safety net: the change is additive (new routes and screens, no migrations). The athlete gate is covered by regression tests, and rollback is reverting the PR.
- Non-blocking behaviour notes:
  - `backend/app/queries/coach_dashboard_query.rb:41-43`: `skipped_sessions` doesn't exclude `type: "rest"`. `Session::TYPES` includes `rest`, and a coach can save one through the calendar (NUTRI-048), so an uncompleted rest session would be listed as «sesión no hecha». The engine doesn't persist rest days today, so the impact is low.
  - `backend/app/queries/coach_dashboard_query.rb:35` / `:41`: the dashboard and the ficha also list check-ins and sessions from before the link's `accepted_at`, i.e. the client's history from before this coach. The client accepted the link, so this looks intended (the coach needs the history), but it isn't stated in the contract.
  - `backend/app/queries/coach_dashboard/alerts_query.rb:55`: `invitation_expired` alerts have no age limit, so an old expired invitation stays on Inicio until it is revoked. This matches the contract; flagged for product validation along with the other provisional defaults.
  - `mobile/src/features/coach-panel/client-file-screen.tsx:59`: if the same screen instance moves from client A to client B and B's request fails with a network error, A's ficha stays on screen under B's URL. The panel UI doesn't offer that navigation today (the back button goes to the list).

## Blockers
- None.

## Suggestions
- Leave rest sessions out of `skipped_sessions` (`.where.not(type: "rest")`) and add a spec.
- Add `panel.client.planOrigin.ai` now, so the reserved origin never shows as raw text.
- Write the role-routing decision flagged as "maybe" in the proposal (role-based route groups in one Expo app, coach under `/panel`) to `context/decisions/` during wrap. `context/services/mobile.md` already describes it.
- Note in the contract whether pre-link history is in or out of the coach's view.

## Verdict
✓ Ready for /nova-wrap
