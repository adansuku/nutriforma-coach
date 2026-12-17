# Review: NUTRI-101

## Pre-review checks
`bash novaspec/guardrails/review-checks.sh NUTRI-101 master` → exit 0:
- ✓ Diff is non-empty.
- ℹ︎ Declared-files check skipped: the script's `awk` uses the gawk-only 3-arg `match()` and fails on macOS BSD awk (`syntax error at source line 5`). Checked by hand instead (see Conventions).
- ℹ︎ No npm lint/test script (Rails backend), skipped.

Gates run by hand inside the dev container:
- RSpec `client_team_spec.rb`, `clients_spec.rb`, `dashboard_spec.rb`: 81 examples, 0 failures.
- RuboCop on the touched controllers, concern, helper, routes and specs: 71 files, no offenses.
- Brakeman: 0 warnings.

## Spec compliance
- [✓] «Equipo» block only for **active** clients: `ClientFile#load_client_file` loads the team only when `active?`, and `show.html.erb` renders `_team` only in the active branch. Invited and archived files have no block (spec at `client_team_spec.rb:149`).
- [✓] `reassign?` → coach select (owner and staff support), shown only when there are 2 or more owner/coach members (`_team.html.erb:347`), with `turbo_confirm`.
- [✓] `manage_assistants?` → add (unassigned org assistants) and remove; assistant reads only (`_team.html.erb:381,392`).
- [✓] Routes nested under `clients` with their own REST controllers (`routes.rb`: `resource :coach`, `resources :assistants`), with no business logic in them: everything goes through `ManageCoachClient`.
- [✓] Scope first (404), then authorize (403): `ClientFile#coach_client` uses `policy_scope`, and the controllers call `authorize` with `:reassign?` / `:manage_assistants?`.
- [✓] Errors: `RecordInvalid` → the file again with `@action_error`, 422 (`render_client_file_error`). Success → 303 with a flash notice. Malformed `client` param → 400 (`params.expect`).
- [✓] Audit: `audit_resource(coach_client)` on every action. The specs cover the support-mode events and "no event on 422".
- [✓] «Invitar cliente»: the select appears in support mode, or when `invite_for_another_coach?` and there are 2 or more coaches. It defaults to the current user. Another coach's `coach_id` without the permission → 403, matching the API (`V1::OrganizationClientsController#create`).
- [✓] Assistant empty states: Inicio drops the «Invitaciones pendientes» card and the «Ir a clientes» button (the `cta` key is removed from both locales and nothing else uses it). Clientes (`_list.html.erb`) already showed no button to the assistant.
- [✓] Ticket acceptance criteria covered by request specs: Diego assigned → sees the client on Inicio and Clientes, read-only (`client_team_spec.rb:273`). Non-owner coach gets no select and a 403 (`:110`, `:176`). An assistant can't assign themselves: 403 when assigned, 404 when not (`:317`). Invalid coach or assistant → 422 (`:196`, `:332`). Other org → 404. Archived → 422 on add and on reassign.
- [✓] i18n: `es` and `en` keys under `backoffice.panel.clients.team` and `invite.coach_*`. No hardcoded text.
- [✓] Manual: `docs/manual/entrenador/clientes.md` (new «Equipo del cliente» section), `inicio.md`, `ajustes.md` and README updated. 3 new screens in `screens.json` and regenerated captures, with the seed extended (second coach, Diego assigned).

## Conventions
- Code, comments and routes are in English; user-facing text goes through i18n. Style is consistent with `ClientsController#archive` (now refactored into the shared `ClientFile` concern, with the same behavior).
- `tasks.md` "Files to touch" lists `_list.html.erb`, but it isn't in the diff. This is justified: the clients list already hid every button from the assistant (`panel_can_invite_clients?`), so it didn't need changing.
- Minor: `backend/app/controllers/concerns/backoffice/panel/client_file.rb:65` hardcodes `"assistant"` while `Organization::COACH_ROLES` is used for the other roles. It works, but it is a magic string next to a constant.

## Decisions
- `permission-matrix-single-poro.md`: respected. Only existing `CoachClientPolicy` predicates are used and no matrix cell changes.
- `pundit-scope-first-then-authorize.md`: respected (scope → 404, then authorize → 403).
- `staff-support-mode-actor.md`: respected. `panel_actor` goes to Pundit and support writes are audited through `audit_resource`.
- `backoffice-erb-propio.md` / `coach-web-session-warden-scope.md`: no conflicts.
- No conflicts.

## Risks
- `DELETE .../assistants/:id` on an **archived** (or invited) link isn't refused. `ManageCoachClient#remove_assistant!` doesn't call `ensure_not_archived!`, so a forced request deletes the assignment and answers 303 (`backend/app/controllers/backoffice/panel/client_assistants_controller.rb:29`). It matches the API and the UI never shows the button there, so the risk is low. The spec only states the archived → 422 rule for add and reassign.
- A forced `POST .../assistants` on an **invited** link succeeds (only archived is refused), matching the API. The block isn't shown there, so this is a minor deviation from "bloque solo en clientes activos", and only reachable by a crafted request by someone who already has `manage_assistants?`.
- Safety net from `tasks.md`: no migrations, and the PR can be reverted. Confirmed: no schema or API changes.

## Blockers
- None.

## Suggestions
- `client_file.rb:65`: use a constant (for example `Membership::ASSISTANT_ROLE` or similar) instead of `"assistant"`.
- Optional, out of this ticket: make `ManageCoachClient#remove_assistant!` refuse archived links, for consistency with `add_assistant!` (this would also change the API, so it belongs in its own ticket).
- Tooling: `novaspec/guardrails/review-checks.sh` uses gawk-only `match(..., m)` and silently skips the declared-files check on macOS.

## Verdict
✓ Ready for /nova-wrap
