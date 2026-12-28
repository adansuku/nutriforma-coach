# backend

## Purpose
Rails 8 API that generates and adjusts personalized nutrition and training
plans, plus an internal ERB admin panel for catalogs, users and subscriptions.

## Public endpoints — mobile API (`/v1`, JWT bearer)
- `POST /v1/auth/register` · `POST /v1/auth/login` · `DELETE /v1/auth/logout` → `{ user }`
  (token issued/refreshed in the `Authorization` response header, devise-jwt)
  NUTRI-043: register accepts `role` (`athlete`|`coach`, anything else 422),
  `organization_name` and `invitation_token` (`RegisterUser`, one transaction:
  a coach gets a one-person org as owner; a token accepts the invitation).
  `DELETE /v1/auth/register` (Devise account deletion) → 422 while the user
  is the last owner of an organization (handover decided in NUTRI-034)
  NUTRI-034: register requires `user[consent]=true` (422 otherwise) and sets
  `users.consented_at`; optional `disclaimer_version`/`disclaimer_accepted_at`.
- `POST /v1/auth/password` `{ user: { email } }` → always 202 (neutral; 429 over
  10/hour per IP) → `PasswordResetEmailJob` (1-minute cooldown per account) →
  `PasswordResetMailer`, link `<APP_WEB_URL>/reset-password?token=` · `PUT
  /v1/auth/password` `{ user: { reset_password_token, password } }` → 204
  (`ResetPassword`, rotates `jti`) or 422 (NUTRI-033,
  `decisions/password-reset-link-to-app-web.md`)
- `PUT /v1/users/me/disclaimer` (sync of the NUTRI-035 acceptance) ·
  `GET /v1/users/me/export` (`ExportUserData` + `UserExportSerializer`, no
  password hash/jti) · `DELETE /v1/users/me` `{ password }` → 204
  (`DeleteAccount`, hard delete with cascade; 422 on wrong password or while the
  user is the last owner of an organization)
- `GET /v1/users/me` → `User` (NUTRI-043: adds `role` and
  `memberships: [{ id, organization_id, organization_name, role }]`)
- `POST|GET|PATCH /v1/profiles` · `GET /v1/profiles/me` → `Profile`
  (`PATCH` goes through `UpdateProfile` and enqueues `RegenerateWeeklyPlansJob`
  with `reason: "profile_changed"` when a plan already exists **and** a
  generation field changed, NUTRI-021/NUTRI-023 — not `POST`, the first-time
  profile creation that drives the user-initiated "generate my plan" action).
  NUTRI-041: `food_aversions` (free text, max 1000, blank -> nil), shown to staff
  in the client ficha and in `/admin/users/:id`; it does not filter the
  generator, so editing it alone never regenerates (`UpdateProfile`).
  NUTRI-042: `secondary_goal` (free text, max 120, blank -> nil) next to `goal`;
  shown in the coach ficha and `/admin/users/:id`; like `food_aversions` it never
  regenerates the plan (`UpdateProfile`).
  NUTRI-023: `meal_times` — the profile stores only overrides (jsonb), the API
  returns the full schedule (`Meal::DEFAULT_TIMES`, PROVISIONAL, + overrides);
  `PATCH` merges partially, a `null` meal drops its override; unknown key or
  non-HH:MM → 422. A `meal_times`-only edit never regenerates
- `POST|GET|DELETE /v1/profiles/injuries` → `Injury` (create/destroy enqueue
  `RegenerateWeeklyPlansJob` with `reason: "injury_changed"` when a
  `TrainingPlan` already exists, NUTRI-021 — R11 applies immediately, not
  just at the next check-in)
- `POST|GET|PATCH|DELETE /v1/profiles/goals` → `Goal` (date-bound goal,
  e.g. "10K on 2026-08-30"; distinct from the permanent `Profile.goal` enum).
  Create/update (on `target_date`/`event_type` change) auto-computes and
  persists `Phase` rows (`AssignPhases`, NUTRI-013) and returns a computed
  `viability` block (`status: "ok"|"warning"`, `message`,
  `min_weeks_required`, `weeks_available`) — never blocks the write, see
  `context/decisions/goal-phase-separate-tables.md`.
- `GET /v1/profiles/goals/:goal_id/phases[/:id]` → `Phase` (read-only;
  rows are auto-calculated by `Rules::PhaseAssigner`, not user-editable)
- `GET /v1/sports` (NUTRI-049) → active sports ordered by `position`:
  `{ key, name, icon, engine_supported, session_types: [{key,name}],
  metrics: [{key,name}] }`; names/labels from i18n, not the DB
- `GET /v1/exercises[/:id]` · `GET /v1/recipes[/:id]` — read-only catalogs,
  **global published only** (NUTRI-045: a private library item is 404 here,
  unless it sits in the user's own plan — NUTRI-048, `show` only);
  the list payload includes `image_url` (NUTRI-014) so plan cards can show photos.
  `show` adds `instructions` (one step per line, nullable) to both (NUTRI-026).
  Exercises also carry `metrics` (NUTRI-049); `?sport=` accepts any sport
  key, an unknown one returns `[]`.
  `GET /v1/recipes` excludes recipes forbidden by the user's profile
  `diet_prefs`/`allergies` (NUTRI-022)
- Every `/v1` request may send `X-Time-Zone: <IANA>` (NUTRI-023):
  `V1::BaseController` wraps the action in `Time.use_zone`; missing/unknown →
  app zone (`Madrid`). Defines "today" for plan calendars and `starts_on` of
  generated plans — see `plan-calendar-in-backend-tz-header`. Jobs enqueued
  from a request (regeneration) inherit its zone: ActiveJob serializes it
- NUTRI-107: training plan detail/generate adds `sessions[].guide` (engine
  `run`/`run_quality` without exercises, else null; computed on read by
  `Rules::RunSessionGuide`, params in `rules_engine.yml` → `run_sessions`)
- `GET /v1/training-plans[/:id]` · `POST /v1/training-plans/generate`
  (NUTRI-048: list `current_first` — started plans first, latest start
  first, then upcoming; plan + session `origin`/`source_block_id`, session
  `name/sport/notes/position`, exercise `duration_seconds/distance_m/
  intensity/rounds/notes/metrics`, `days[].session_ids` (all, by position).
  NUTRI-023: list adds `ends_on`; detail adds `today_day`, `period`,
  `days` ×7 with `rest`/`session_id`, and `sessions[].date` —
  `PlanCalendarSerializer` over `Rules::PlanCalendar`.
  NUTRI-024: each session and exercise carries `completed`/`completed_at`.
  NUTRI-049/108: 422 `{ error }` when the profile's sport is not
  `engine_supported` AND the athlete has an active coach link —
  `GenerateTrainingPlan::UnsupportedSport`; without one, a generic plan)
- `GET /v1/nutrition-plans[/:id]` · `POST /v1/nutrition-plans/generate`
  (NUTRI-022: response adds `unfilled_meals: [{day, type}]` for slots with
  no eligible recipe; `POST /v1/meals/:id/substitute` → 422 on a forbidden recipe.
  NUTRI-024: each meal carries `completed`/`completed_at`, plus
  `intake_by_day: [{ day, consumed, target }]`.
  NUTRI-023: same calendar fields (`days` without `rest`), each meal adds
  `date` and `time` (NUTRI-048: the meal's own `time`, else the owner's
  `meal_times`); meals ordered by day, time, position. NUTRI-048: list
  `current_first`, plan `origin/source_block_id`, meal `servings/notes/origin`)
- `PUT|DELETE /v1/session-exercises/:id/completion` ·
  `PUT|DELETE /v1/sessions/:id/completion` · `PUT|DELETE /v1/meals/:id/completion`
  (NUTRI-024) — idempotent mark/unmark as done; 200 with the resulting state
  (exercise → also `session`; meal → also `intake` of its day); foreign or
  missing row → 404
- `POST /v1/session-exercises/:id/substitute` · `POST /v1/meals/:id/substitute`
  (NUTRI-045: the replacement must be `global.published`; a draft, a private
  library item or an unknown id → 404 — contract change, drafts used to pass)
- `GET /v1/substitutions` · `GET /v1/adjustments`
- `GET /v1/checkins` · `POST /v1/checkins` (NUTRI-021: enqueues
  `RegenerateWeeklyPlansJob` after the Adjustment is persisted — see Key
  domain objects) · `GET /v1/checkins/prepare` (`workouts_done` = distinct
  days with a `session` completion of the latest training plan, NUTRI-024)
- `GET|POST /v1/measurements` · `GET /v1/progress`
- Coach platform (NUTRI-043): `GET /v1/organizations` · `GET|PATCH
  /v1/organizations/:id` (PATCH owner) · `GET|PATCH|DELETE
  /v1/organizations/:organization_id/memberships[/:id]` (list any member;
  change role/remove owner only, 422 on the last owner) · `GET|POST|DELETE
  /v1/organizations/:organization_id/invitations[/:id]` (owner;
  `OrganizationInvitationsController`, returns the token, no email yet) ·
  public `GET /v1/invitations/:token` (preview, no token) · `POST
  /v1/invitations/:token/accept` (201 `{ membership, organization }`).
  Non-member → 404, member without permission → 403
- Coach ↔ client (NUTRI-044, `coach_clients` row = client invitation, see
  `client-invitation-is-the-link-row.md`): `GET|POST
  /v1/organizations/:organization_id/clients` · `GET|PATCH .../clients/:id`
  (`engine_plans`; `coach_id` owner only via `reassign_clients`) · `POST
  .../clients/:id/archive` · `PUT|DELETE .../clients/:id/assistants/:user_id`
  (`OrganizationClientsController`, `CoachClientPolicy` + Scope by
  `view_clients` reach). Client side: `GET|DELETE /v1/coach`, public `GET
  /v1/client-invitations/:code`, `POST /v1/client-invitations/:code/accept`;
  register accepts `invitation_code`. The preview adds `viewer_relation`
  (`own`/`member`/null) when a valid token is sent (NUTRI-105). User JSON adds `coach`
  (`CoachClientSerializer.for_client`). `User#coach_managed_plans?` (active
  link, `engine_plans` false) → generate endpoints 409 and
  `RegenerateWeeklyPlansJob` skips the user
- Coach library (NUTRI-045, contract `docs/03-api/contrato-api.md` §11):
  `/v1/organizations/:organization_id/library/{exercises|recipes|foods}` —
  `GET` index (200, `library_for(org)` ordered by name; filters `q`
  (unaccent), `status`, `origin=global|organization`, `favorites=true`;
  exercises `sport/muscle_group/equipment/level/type`; recipes `tags` (all),
  `exclude_allergens`, `kcal|protein|carbs|fat_min/_max` inclusive; foods
  `tags`, `exclude_allergens`; unknown status/origin → `[]`) · `GET :id` 200 ·
  `POST` 201 · `PATCH|PUT :id` 200 · `DELETE :id` 204 (422
  `errors.library.in_use` when a plan/recipe/block references it) · `POST
  :id/duplicate` 201 · `PUT|DELETE :id/favorite` 200. One base
  `LibraryItemsController` + `LibraryExercises/Recipes/FoodsController`
  (`PERMITTED`, `FILTERS`, `wrap_parameters :item`: flat or `{ item: {} }`
  bodies). Non-member / other org's item / global draft → 404; global item on
  PATCH/DELETE → 403 `errors.library.global_read_only`. Recipe `foods: [{
  food_id, quantity_g, note }]` replaces ingredients (absent keeps, `[]`
  clears, malformed or outside the org library → 422); macros always
  computed. Foods force `source: own`, allergens ⊆ `Profile::ALLERGIES`;
  `image_url` forces `image_origin: own`. `LibraryItemSerializer` adds
  `status organization_id created_by_id copied_from_id origin favorite
  updated_at` (+ recipe `allergens`, detail `foods`)
- Coach blocks (NUTRI-046 training, NUTRI-047 nutrition; contract
  `docs/03-api/contrato-api.md` §12):
  `/v1/organizations/:organization_id/blocks` — `GET` index (200, org blocks
  ordered by name, id; filters `q` (unaccent), `kind` (comma list),
  `sport/session_type/status/source` exact, `tags` (all), `exercise_id`,
  `recipe_id` (meal/day blocks using it), `mine=true`) · `GET :id` 200 ·
  `POST` 201 · `PATCH|PUT :id` 200 (optional
  `version` → 409 `{ error, current_version }` when stale; `kind` change →
  422) · `DELETE :id` 204 (422 `errors.blocks.in_use` when a slot uses it) ·
  `POST :id/duplicate` 201 · `POST from_session` 201 (`session_id`, `name`,
  optional `description/tags/status/sport`) · `POST from_plan_day` 201
  (`nutrition_plan_id`, `day` 1..7, `name`, optional
  `description/tags/status/sport`; plan out of reach → 404, day outside
  1..7 / day without meals → 422) · `POST :id/scale` (`target_kcal` integer
  100..10000, `in_place` default false, `version`; copy → 201, in place →
  200, stale → 409, week/training block, out-of-range target, no kcal or a
  scaled serving > 50 → 422; copy authorizes `create?` as draft, in place
  `update?`) · `GET :id/schedule` 200 (`{
  block_id, length_days, days: [{ day_offset, sessions: [{ position, block
  }] }] }`, 422 `errors.blocks.too_deep`; nutrition kinds → 422
  `errors.blocks.not_supported`). `BlocksController` +
  `BlockSchedulesController`, shared `V1::OrganizationBlocks` concern (org
  from `current_user.organizations` → 404, block scoped to the org → 404,
  `LibraryItemPolicy::Context`). `wrap_parameters :block` (flat or `{ block:
  {} }`). `exercises: [{ exercise_id, sets, reps, duration_seconds,
  distance_m, intensity, rest_seconds, rounds, notes, metrics }]` /
  `recipes: [{ recipe_id, servings, meal_type, time, notes }]` /
  `slots: [{ child_block_id, day_offset }]` replace rows (absent keeps,
  `[]` clears, malformed → 422); referenced exercises/recipes/children out
  of reach → 422, never 404. All six kinds accepted; `exercises` on a
  nutrition block / `recipes` on a training block / `session_type` on a
  nutrition block → 422. `BlockSerializer.summary/detail/schedule` (summary
  carries `nutrition` — `{ totals, daily_average, days_count, complete,
  diet_tags, allergens }`, null for training kinds; detail adds
  `length_days` + `exercises`, `recipes` (row + recipe summary with
  `allergens` + row `totals`) and `meals` (`[{ meal_type, time,
  recipe_row_ids, totals }]`), or `slots` with child summary;
  `items_count` precomputed by `BlocksQuery.items_counts`, nutrition by
  `Blocks::NutritionQuery`, so the serializer never queries). NUTRI-052:
  nullable `blocks.target` jsonb (`{ kcal, protein, carbs, fat }`, each
  optional; normalized/validated by `Nutrition::BlockTarget` in the model;
  nutrition kinds only, training → 422 `not_supported`; `PATCH` without
  `target` keeps it, `null`/`{}` clears it); summary/detail return it,
  `DuplicateBlock` copies it, `ScaleBlock` sets `target.kcal` and scales the
  macro targets (`BlockTarget.scale`)
- Client calendar (NUTRI-048, contract `docs/03-api/contrato-api.md` §13):
  `/v1/organizations/:organization_id/clients/:client_id/calendar`
  (`client_id` = coach link id) — `GET` (`from`/`to`, default current ISO
  week, ≤ 92 days → `{ from, to, days: [{ date, sessions, meals }],
  undo_available }`) · `POST apply` (`block_id, starts_on, until?,
  weekdays?, mode, meal_type?, dry_run?`) · `POST copy` (`from, to` ≤ 28
  days, `targets` 1–12, `scope` all|training|nutrition) · `POST move` (`type,
  id, to_date, position?`) · `POST engine-draft` (`starts_on, scope, mode`) ·
  `POST undo` (200) · `GET operations` (`limit` 20, max 100) · `POST
  operations/:id/reapply` · `PATCH|DELETE sessions/:id`, `PUT
  sessions/:id/exercises` · `PATCH|DELETE meals/:id` (point edits, not
  undoable). Writes → 201 `{ operation, report: { conflicts, warnings,
  blocked, kept, counts } }`, dry run → 200 `{ dry_run: true, report }`.
  `Calendar::Error` → 422 `{ error, code, details? }` (`errors.calendar.*`).
  `ClientCalendarsController` + `ClientCalendarOperations/Sessions/
  MealsController`, shared `V1::ClientCalendarScope` (org → link via
  `CoachClientPolicy::Scope` → 404, then `ClientCalendarPolicy`; inactive
  link → 422 `client_not_active`; any write with `engine_plans` on → 422
  `engine_plans_enabled`, reads still work). `reapplicable` only on the
  latest not-undone link of a reapply chain. Generators raise
  `CoachPlanProtected` on a plan whose `origin` ≠ engine (`/generate` → 409,
  `RegenerateWeeklyPlansJob` logs and skips; its "current week" is
  `current_first(today)`, not `max(week)`)
- No coach-panel read endpoints: `GET /v1/organizations/:id/dashboard` and
  `…/clients/:id/overview` (NUTRI-050) were removed in NUTRI-074 with the
  app's panel; `/admin/panel` calls their query objects directly (below).
- `GET /up` — health check

## Admin panel (`/admin`, session auth, `Backoffice::` namespace)
Staff-only internal manual (NUTRI-040): `/admin/manual` CRUD over `ManualEntry`
(Markdown via kramdown + allowlist sanitize; any admin reads/edits, superadmin
deletes); `rake manual:seed` (run by `db:seed`) creates the missing entries from
`db/manual/*.md`, never overwriting.
Dashboard · recipes · foods · exercises CRUD · users (show, `PATCH :subscription`
— superadmin only, see Authorization) · `ai_review` · `search` (NUTRI-020,
`GET /admin/search?q=`, `BackofficeSearchQuery` in `app/queries/` —
accent-insensitive `ILIKE` via the `unaccent` extension, grouped results:
published recipes/exercises, all foods, users by name/email). NUTRI-045:
catalog lists, search and dashboard counts read `global` only (staff never
see organizations' private library items). Organizations
(NUTRI-043, read-only): `GET /admin/organizations[?q=]`
(`BackofficeOrganizationsQuery`: member count + first owner email in one
query) and `/admin/organizations/:id` (members, pending invitations, never
the token); the user page shows the account role and an Organizations card.
NUTRI-075: list rows and the show page have «Abrir panel» (support mode,
below); the show page lists the last 20 `SupportEvent`s
(`SUPPORT_EVENTS_LIMIT`), and an invitation with no inviter reads «Staff de
Nutriforma».
NUTRI-046: deleting a recipe/food/exercise goes through
`Library::DestroyItem`; one still in use (plan, recipe or block — since
NUTRI-047 also a recipe in a nutrition block) is kept and
the list shows an alert (`backoffice.<kind>.in_use`) instead of failing. Recipe/exercise
forms carry `image_url` + `image_origin` + `image_credit` and a 16:9 preview
(placeholder SVG when empty). Exercises (NUTRI-049): the sport select and
the sport filter chips are built from `Sport.active.ordered` (11 sports, gym first, no
hard-coded list; the gym chip also lists strength); the form adds `technique` to the type select and
"Métricas de prescripción" checkbox chips over `Sport::METRICS` (the
controller strips the hidden blank value); the model rejects metrics outside
the exercise's sport. Cards and the user profile show `sport_name` (i18n).
Visual system shares design tokens with mobile
(Barlow/Barlow Condensed, `docs/08-diseno/diseno-y-ux.md` §Sistema visual
claro) via `app/assets/tailwind/application.css`'s `@theme` block — hand-rolled
ERB + Tailwind, not Avo (see `context/decisions/backoffice-erb-propio.md`).
All user-visible view/controller strings go through `I18n.t` under the
`backoffice:` namespace in `config/locales/es.yml`.
Logged-out admin screens (NUTRI-069): `config.scoped_views = true`, views
for sign in, forgot/reset password and the reset e-mail in
`app/views/admins/`, rendered with the `backoffice_auth` layout
(`WebController#layout_by_resource`, admin Devise controllers only); texts in
`devise.es.yml` (`devise.sessions.new.*`, `devise.passwords.*`,
`devise.shared.*`). `:turbo_stream` is a Devise navigational format so a
Turbo-submitted wrong password re-renders the form with the flash instead of
a bare 401. `Rack::MethodOverride` is added back in `config/application.rb`
(api_only drops it): without it sign out and every PATCH/PUT/DELETE form in
`/admin` fails in the browser.

Public web onboarding (NUTRI-100, logged out, `WebController`):
`GET|POST /admin/sign_up` (`Admins::CoachSignUpsController`, `CoachSignUpForm`
→ `RegisterUser`, coach + organization) and `GET /admin/invitations/:token`
with `POST …/register|sign_in|accept` and `DELETE …/session`
(`Admins::MemberInvitationsController`, state in `InvitationVisit`; the email
always comes from the invitation). Both start the `:coach` web session through
`Backoffice::CoachSignIn`, shared with the login: signs out staff, ends support
mode, renews the session. Settings shows the invitation link (owner only).

Web account (NUTRI-103, no `/v1` change). Recovery: `POST /admin/password`
(`Admins::PasswordsController`) always answers the same 303 + neutral notice and
enqueues `BackofficePasswordResetEmailJob` (subclass of `PasswordResetEmailJob`:
`Admin` first → Devise's email and `/admin/password/edit`; else a `User` with a
membership → `PasswordResetMailer#panel_reset_link`; an athlete gets nothing);
10/hour per IP. Members set it in `GET|PUT /admin/reset_password`
(`Admins::MemberPasswordsController`, `MemberPasswordForm` → `ResetPassword`; 410
on an unusable token; success signs out this browser, no automatic sign-in).
Consent: `AccountForm#consent` is required in both sign-ups → `consented_at`; an
existing account accepting an invitation gives it only when it has none
(`InvitationVisit#asks_for_consent?`, `AcceptInvitation(consented_at:)`). Policy
link: `LegalHelper#privacy_policy_url` (`PRIVACY_POLICY_URL`). «Mi cuenta»
`GET|PATCH /admin/panel/account` (`UpdateAccount`: a new email needs the current
password), `PATCH …/account/password` (`ChangePassword`: rotates `jti`, other
web sessions fall, this one is renewed), `GET …/account/export`
(`ExportUserData` as a file); `PersonalScreen` sends support mode home. Rename:
`PATCH /admin/panel/settings` (`RenameOrganization`, `OrganizationPolicy#update?`,
audited in support mode). These services work on a copy of the record, so a
refused value never reaches the menu.

Coach panel (NUTRI-073, `/admin/panel/…`, `Backoffice::Panel::*`, helpers
`backoffice_panel_*`): `/admin/sign_in` (`Admins::SessionsController`) tries
`Admin` first, then a `User` with a valid password and ≥1 membership, signed
in to the Warden scope `:coach` (not a Devise mapping → no JWT, never
authenticates `/v1`; serialized as id + salt in
`config/initializers/warden_coach_scope.rb`; remember-me ignored). Athlete
without membership → `backoffice.auth.app_only_account` (422). Signing in
with one kind logs the other out; sign out clears both. A coach on staff
routes → `/admin/panel`; an admin on `/admin/panel` → `/admin` (unless in
support mode, NUTRI-075, below); a coach who
lost every membership is logged out (`backoffice.panel.access.no_memberships`).
`BaseController`: `pundit_user` = the coach `User`, same policies and
`Organizations::PermissionMatrix` as the API; `policy_scope(...).find` → 404
out of reach / other org, `Pundit::NotAuthorizedError` → rendered 403
(`shared/forbidden`). `RecordNotFound` in either backoffice base controller
and unknown `/admin/*` URLs → own 404 inside the shell (`Backoffice::NotFoundPage`,
catch-all routes declared last; signed out → login). Outside the layout:
static `public/{404,422,500}.html`. Active org = `session[:panel_organization_id]` if still
a membership, else the oldest; switcher `PATCH /admin/panel/organization`
(only with several memberships). Screens: dashboard (`CoachDashboardQuery`
+ `CoachDashboard::AlertsQuery` over the `view_clients` scope, "today" =
`Time.zone.today` (Madrid): `counts`, `pending_checkins` (today-6..today),
`skipped_sessions` (today-7..today-1, not completed, no rest days), `alerts`
`no_checkin`/`injury`/`invitation_expired`, each newest first, max 20),
`clients` index (`CoachClientsQuery`; status chips + search, GET params,
Turbo Frame `clients_list`, no pagination) / `new` + `create` (`InviteClient`, redirects
to the ficha with code and links) / `show` (`ClientOverviewQuery`, authorized
with `CoachClientPolicy#overview?` = `view_client_data`: profile, active goals,
injuries, last 8 check-ins, 12-week `ProgressQuery`, plans via
`current_first(today)`; only an active link shows data; invited →
code, links, revoke) / `archive` (`ManageCoachClient`); NUTRI-101 «Equipo»
of an active client's file (`#client-team`, `ClientFile` concern `load_team`):
`client_coaches#update` (PATCH, `reassign?` = owner, select only with ≥2
owner/coach members) and `client_assistants#create/destroy` (`manage_assistants?`
= owner all, coach own; `:id` is the assistant's user id) over `ManageCoachClient`,
the assistant reads only; `new`/`create` let the owner pick the coach
(`coach_id`, same ≥2 rule); the assistant's Inicio has no pending-invitations
card nor «Ir a clientes» (no API/schema change), `settings`
(`memberships` update/destroy via `ManageMembership`, `invitations`
create via `InviteMember` / destroy = `revoke!`; owner only, others read-only),
`library_exercises` (NUTRI-051, `/admin/panel/library/exercises`, `library`
redirects there: index with `Library::ExercisesQuery` filters in GET params +
Turbo Frame `library_list`, new/create/edit/update via `Library::SaveItem`,
destroy via `Library::DestroyItem` (in use → alert), `duplicate`
(`Library::DuplicateItem` → edit of the draft copy), `favorite` PUT/DELETE
(`Library::Favorites`, turbo_stream); edit of a global item → `read_only`
view (403);
authorized with `LibraryItemPolicy` contexts), `library_recipes` (NUTRI-052,
`/admin/panel/library/recipes`, same shape as `library_exercises` over
`Library::RecipesQuery`: diet tags, `exclude_allergens`, kcal min/max,
protein min, `meal_type`, origin, status, favourites; ingredient rows →
`Library::SaveItem` `ingredients:` (macros computed on save); global →
`read_only` 403 view with «Duplicar para editar»; in use → alert) and
`recipe_food_pickers` (`library/recipes/picker/foods`, `Library::FoodsQuery`,
max 30), `blocks` (NUTRI-051 training kinds; NUTRI-052 all six kinds, list
grouped Entreno/Dieta with kcal/macros/diet chips: index per `?kind=` + search, new/create/edit/update →
one `Blocks::SaveBlock` call with the whole form (rows replaced, `version` →
`Blocks::StaleVersion` re-renders 409 with the draft; 422 re-renders the
submitted rows), destroy (in use → alert), `duplicate` (`Blocks::DuplicateBlock`
→ the copy's editor); form parsing in the
`Backoffice::Panel::BlockEditorForm` concern) and `block_pickers`
(`blocks/picker/exercises|blocks`, Turbo Frame `block_picker_results`, max 30,
each result carries its editor row in a `<template>`; NUTRI-052:
`blocks/picker/recipes` (q + `meal_type`) and `blocks` with `parent_kind`
`nutrition_day` → saved meals (rows copied into the franja) /
`nutrition_week` → saved days). NUTRI-052 also: `POST
blocks/nutrition_preview` (the editor form → Turbo Stream replacing the
totals panels from `Blocks::DraftNutrition`; the edit page renders the same
partials; no writes) and `POST blocks/:id/scale` (meal/day,
`Blocks::ScaleBlock`, copy → its editor, in place → `version`/409; scale
failure → alert); NUTRI-053 client calendar over the NUTRI-048 services
(no API change): `calendar` (`calendars#index`, chooser of active clients in
reach) and, nested in `clients/:client_id`, `resource :calendar`
(`client_calendars#show`, `?view=week|month&date=&filter=all|training|nutrition`,
`Calendar::ViewRange` + `ClientCalendarGrid` presenter over
`ClientCalendarQuery`; day kcal vs the covering nutrition plan's `target_kcal`
via `Nutrition::TargetDeviation`), `apply/new`+`apply`, `copy/new`+`copy`,
`engine_draft`, `move`, `undo`, `blocks` (side panel), `operations` (+
`reapply`), `sessions/:id` edit/update/destroy/`save_as_block`,
`meals/:id` edit/update/destroy, `days/:date/save_as_block`. Concerns
`Backoffice::Panel::ClientCalendarScope` (scope → 404, `ClientCalendarPolicy`
show?/edit? → 403, inactive link → client file, `Calendar::Error` → alert),
`CalendarOperationFlow` (no `confirm` → `dry_run` preview in the
`calendar_dialog` frame; `confirm=1` → write → 303 with summary + «Deshacer»),
`CalendarItemEditing`; `performed_by`/author = `panel_author` (nil in
support mode); and `messages|ai` → `coming_soon#show`. One `backoffice`
layout for both areas (`backoffice_area` :staff/:coach): ≥1024 px sidebar
with labels, 768–1023 icons only, <768 top bar + dropdown. Stimulus via
importmap (`menu`, `auto_submit`, `filter_form`, `clipboard`; NUTRI-051:
`hotkey` (`/` focuses a search), `block_editor` (rows in the DOM as hidden
inputs: picker, several days at once, «Repetir ×N», Alt+↑/↓, ⌘/Ctrl+S,
unsaved-changes guard), `library_metrics`, `library_image_preview`;
NUTRI-053: `calendar_dialog` (native `<dialog>` around the
`calendar_dialog` frame), `calendar_dnd` (native HTML5 drag and drop: card →
day posts `move`, block → day opens the apply dialog), `calendar_drawer`
(blocks panel as a drawer below 1536 px);
NUTRI-052: `nutrition_preview` (debounced ~300 ms POST of the editor form;
`block_editor` disables «Escalar» while dirty), `recipe_ingredients` (food
picker: `/` opens, Enter adds the first, Esc closes; rows add/remove/
reorder)). Texts under
`backoffice.panel.*` (library and blocks in their own
`config/locales/panel_library.*.yml` and `panel_blocks.*.yml`).

Staff support mode (NUTRI-075): an `Admin` opens any organization's coach
panel with its owner's rights. Enter `POST /admin/organizations/:id/support`
(`Backoffice::SupportSessionsController`: stores
`session[:support_organization_id]`, records `enter`, plus `exit` for the
previous org if it changes; same org again → no event); exit `DELETE
/admin/panel/support` (`Backoffice::Panel::SupportSessionsController` →
the org's staff page with `backoffice.support.exited`). Shared key/event
helpers in the `Backoffice::SupportSession` concern; signing out records
`exit` (`end_support_session`), signing in (admin or coach) drops the key.
In the panel, the `Backoffice::Panel::SupportMode` concern (included by
`Panel::BaseController`): `support_mode?` = no coach + an admin + the org
still exists (deleted → key cleared, `/admin` with
`backoffice.support.organization_gone`); `panel_actor` = the coach or a
`SupportActor` (PORO, `Data.define(:admin, :organization)`, `id` nil,
`role_in` → `"owner"` for that org only, `SupportActor::ROLE`, provisional)
→ `pundit_user` and queries; `panel_author` = the coach or **nil** (written as
`created_by`/`invited_by`, so staff-made items have no author and only an
owner publishes/deletes them); `current_role` = membership role or `owner`.
`after_action :audit_support_write`: every non-GET with status < 400 in
support mode → `SupportEvent` (`create`/`duplicate` → create,
`destroy`/`unfavorite` → destroy, else update; controllers name the record
with `audit_resource(record, action:)`, else `params[:id]`); skipped for
`blocks#nutrition_preview`, the org switcher and exit. Not available in
support mode: favorites (star and filter hidden, the endpoint 403s), the
org switcher (hidden; `PATCH /admin/panel/organization` → home, nothing
changes). Inviting a client: `client[coach_id]` picker (owners/coaches,
default the oldest owner) → `InviteClient(invited_by: nil, inviter_role:,
coach_id:)`. Layout: `_support_bar` (sticky, `data-turbo-permanent`, «Salir»)
on every panel screen, also mobile; `_account` shows the admin as «Staff de
Nutriforma». Texts in `config/locales/support.*.yml`. See
`context/decisions/staff-support-mode-actor.md`.

## Authorization (Pundit, `app/policies/`)
- `ApplicationPolicy` base (deny-by-default) + one policy per user-owned
  resource: `Profile`, `Injury`, `Goal`, `Phase`, `Checkin`, `Measurement`,
  `TrainingPlan`, `NutritionPlan`, `Session`, `SessionExercise`, `Meal`, `Substitution`,
  `Adjustment`, `Admin`, plus `Organization`, `Membership`, `Invitation`
  (NUTRI-043). Ownership check is `record.user_id == user.id` or
  via the owning association (`injury.profile.user_id`,
  `goal.profile.user_id`, `phase.goal.profile.user_id`,
  `session_exercise.session.training_plan.user_id`, `meal.nutrition_plan.user_id`).
  `GoalPolicy#show?/update?/destroy?` only — `index?`/`create?` for goals
  authorize against `ProfilePolicy` instead (same as `Injury`), since
  there's no `Goal` record yet at that point.
- **Scope-first, authorize-second** (never the other way): every v1
  controller keeps its pre-existing manual scope (`current_user.x.find`, or
  an explicit `owned_*` join) as the actual access barrier; `authorize` is
  added on top as an explicit, auditable, `verify_authorized`-enforced
  layer — not a replacement. Cross-user access stays 404, never leaks to
  403. See `context/decisions/pundit-scope-first-then-authorize.md`.
- Actions with no individual record to check (`index`, `generate`, `create`
  before persistence) authorize against `current_user`/`current_admin`
  itself — always pass `policy_class:` explicitly in that case (Pundit
  otherwise infers a nonexistent `UserPolicy`/`AdminPolicy` from the class).
- `Backoffice::BaseController` needed its own `Pundit::Authorization` +
  `pundit_user` override (→ `current_admin`) — it inherits `WebController`,
  not `ApplicationController`, so it didn't have Pundit wired at all before.
- Organization policies (NUTRI-043) inherit `OrganizationScopedPolicy`: it
  resolves the user's role with `user.role_in(organization)` (NUTRI-075:
  `User#role_in`/`#organization_roles` read memberships; `SupportActor`
  answers `owner` for its one organization) and asks
  `Organizations::PermissionMatrix` (`app/domain/organizations/`, PORO,
  9 actions × owner/coach/assistant/athlete, provisional) — permissions are
  changed in the matrix, never in a policy. See
  `context/decisions/permission-matrix-single-poro.md`. Controllers scope to
  `current_user.organizations`/`memberships` first (404), then authorize (403).
  The generic 404 body is localized (`errors.not_found`), never the raw
  exception message.
- `LibraryItemPolicy` (NUTRI-045) < `OrganizationScopedPolicy`; the record
  is a `LibraryItemPolicy::Context(organization, item, status)` (`status` =
  the one the body asks for). Read/favorite: any member (item visible: global
  published or of this org). Create: `edit_library`, plus `publish_library`
  unless the requested status is draft/absent. Update: never on global;
  `edit_library` (assistant `:draft` → only items in `draft`) and, if the
  status changes, `publish_library`. Destroy: `publish_library`. Publish
  reach: owner `:all`, coach `:own` (`created_by_id == user.id`;
  `created_by_id` NULL → owner only), assistant never. Duplicate:
  `edit_library` + visible. Controller looks the item up in
  `Model.library_for(org)` first (404), then authorizes (403).
  NUTRI-046: blocks reuse it as is (`Block#global?` is always false,
  `#published?`); `from_session` authorizes `create?` after finding the
  session in `Blocks::SessionsInReachQuery` (404 when out of reach).
  NUTRI-047: `from_plan_day` the same over
  `Blocks::NutritionPlansInReachQuery`; `scale` authorizes `create?` with
  status draft for the copy and `update?` on the block for `in_place`.
- `ClientCalendarPolicy` (NUTRI-048) < `OrganizationScopedPolicy`, record =
  the `CoachClient` link: `show?` → `view_clients`, `edit?` → `assign_plans`
  (assistant 403). Reach (`:all`/`:own`/`:assigned`) lives in the `ClientReach`
  module, shared with `CoachClientPolicy`. NUTRI-050: `ClientReach` maps
  `:read_only` (assistant on `view_client_data`) to the assigned clients;
  `CoachClientPolicy#overview?` checks `view_client_data`.
- Role gate: `Admin#role` is `"superadmin"`/`"operator"` (English in the DB,
  despite Spanish "operador" in prose docs). Only
  `Backoffice::UsersController#subscription` is superadmin-gated today —
  catalog CRUD and user view/support remain open to both roles (no
  documented restriction there).

## Key domain objects
- Coach platform (NUTRI-043): `User#role` (`athlete`|`coach`, account type);
  `Organization`; `Membership` (`owner`|`coach`|`assistant`, unique per
  org+user, ≥1 owner kept by `ManageMembership`); `Invitation`
  (`coach`|`assistant`, `has_secure_token`, 7-day TTL, status computed:
  pending/accepted/revoked/expired, one pending per org+email). Services:
  `RegisterUser`, `CreateOrganization`, `InviteMember`, `AcceptInvitation`
  (email must match, user becomes `coach`), `ManageMembership`. Client links
  arrived in NUTRI-044; invitation emails are still pending (NUTRI-059).
  NUTRI-075: `Invitation#invited_by` is optional (nil when staff invited in
  support mode). `InviteClient` takes `invited_by: nil` + `inviter_role:`
  + `coach_id:` for staff.
- Staff support mode (NUTRI-075): `SupportActor` (`app/models/`, PORO,
  `Data.define(:admin, :organization)`, never persisted, `id` nil,
  `support?` true, `role_in`/`organization_roles` like `User`);
  `SupportEvent` (`support_events`: `admin` (FK restrict), `organization`
  (FK cascade), `action` enter/exit/create/update/destroy (check
  constraint), optional `resource_type`/`resource_id`, `detail`
  `controller#action`, only `created_at`; rows are never updated, `.recent` newest first).
- `Rules::AdjustmentEngine` — pure PORO, evaluates check-in rules **R1–R11**
  and picks the governing adjustment. Meta-rules: at most one calorie
  adjustment, capped at ±`max_calorie_adjust_pct`; volume never increases
  while `ctx.current_phase == "taper"` (same cap mechanism, not a rule — see
  `context/decisions/taper-volume-cap-over-standalone-rule.md`); priority
  **safety (R11) >** recovery > adherence > calories > comfort. Adding a
  rule is one line in `RULES`; a new `Adjustment`/`CheckinContext` field
  needs a default in `CheckinRules::Base#build_adjustment` (`Data.define`
  has no native defaults — see decision).
- `Rules::PhaseAssigner` / `Rules::ViabilityCheck` / `Rules::PhaseDurations`
  (NUTRI-013) — pure POROs, compute a `Goal`'s `Phase` rows backward from
  `target_date` and a viability warning when the deadline is short.
  `PhaseDurations` is a PROVISIONAL per-`event_type` table, fail-open
  (uncatalogued types get a generic fallback). `AssignPhases` persists the
  computed phases (transaction, replaces on re-assignment).
- `Rules::CheckinRules::RuleR11` — safety, top priority. Fires when the
  profile has active `Injury` records; excludes their mapped
  `Exercise#muscle_group` from the next generated `TrainingPlan`
  (`excluded_muscle_groups` on `Adjustment`, consumed independently by
  `GenerateTrainingPlan` — not persisted on the AR `Adjustment` record).
  Escalates to a "consulta a un profesional" message after
  `injury_persistence_weeks` (default 3, PROVISIONAL) of check-in history
  since the injury was reported.
- `Rules::PlanCalendar` (NUTRI-023) — pure PORO, the single place that maps
  plan day ↔ date: day N = `starts_on + (N - 1)`, week `starts_on..+6`,
  `today_day` (1–7 or nil), `period` (`upcoming`|`current`|`finished`, no
  `% 7` wrap), `days`, `training_days` (explicit rest). `today` is injected
  (`Time.zone.today` in the request zone).
- `Rules::InjuryZoneMap` — PROVISIONAL `Injury#area` (Spanish free text) →
  `Exercise#muscle_group` mapping, pending expert validation. Fail-open: an
  unmapped area excludes nothing (no logging yet).
- `Rules::` also holds `CalorieCalculator` (now also `#target_with_delta`,
  NUTRI-021 — applies a check-in's delta incrementally on top of a prior
  week's `target_kcal`, same floor as `#target`), `MacroCalculator`,
  `MacroTargets`, `TrainingPlanBuilder` (now also `volume_delta_pct:`,
  scales strength `sets` within the level template's own range),
  `NutritionPlanBuilder`, `Athlete`, `CheckinContext`, `Config`,
  `RecipeFilter` (NUTRI-022 — diet/allergy eligibility; allergens come from
  `Recipe.with_allergens`, closed values in `Profile::DIET_PREFS`/`ALLERGIES`,
  see `context/decisions/diet-allergies-closed-values.md`)
- `RegenerateWeeklyPlansJob` (NUTRI-021, first real Sidekiq-queued job in
  the project) — closes the weekly loop: for `reason: "checkin"` (default)
  generates the next week (`checkin.week + 1`, a stable value — never
  recomputed from `plans.maximum(:week)`, which would break retry
  idempotency) applying the latest `Adjustment`'s deltas; for
  `"injury_changed"`/`"profile_changed"` regenerates the current active
  week in place with no delta. See
  `context/decisions/first-sidekiq-job.md`,
  `context/decisions/incremental-weekly-adjustment.md`.
- `Sport` (NUTRI-049) — catalog table, source of truth for `Exercise#sport`
  and `Profile#sport`. Closed vocabularies `Sport::SESSION_TYPES` /
  `Sport::METRICS`; `engine_supported` marks what the MVP 1 engine can plan
  (gym, trail, road = running, strength; gym is planned as strength). Rows come from `config/sports.yml` via
  `SportCatalog.sync!` (idempotent upsert by `key`, never deletes — retire a
  sport with `active: false`); also run in RSpec `before(:suite)`. Display
  names and labels are i18n (`sports.names/session_types/metrics`). The
  create migration inserts the 10 base keys so validation works after
  `db:prepare` without seed (`gym` only comes from `catalog:sports`). Filter
  exercises or blocks by sport with `Sport.content_keys(key)`, never with the bare
  key: gym shares the strength content (`Sport::SHARED_CONTENT`). See
  `context/decisions/sports-catalog-table-i18n-names.md`, `sport-shared-content.md`.
- `SportReference` concern (Exercise, Profile) — validates `sport` against
  `Sport.active` only when it changes (a later-deactivated sport doesn't
  block unrelated updates); `#sport_name` for display. `Exercise#metrics`
  (string[]) must be a subset of its sport's metrics; new type `technique`.
- Engine scope (NUTRI-049/108): `GenerateTrainingPlan.supports?(profile)` is
  true for no sport or an `engine_supported` one; `.plannable?(user)` also
  when there is no active coach link (generic all-strength plan,
  PROVISIONAL). Not plannable → `#call` raises `UnsupportedSport` (i18n) →
  422, and `RegenerateWeeklyPlansJob` skips training quietly. Candidates are
  published exercises with sport nil, `general` or engine-supported only, so boxing/Hyrox
  strength-type exercises never reach MVP 1 plans. `BuildAthlete#met_key`
  falls back to the strength MET for unsupported sports (PROVISIONAL, expert).
- Services: `ProcessCheckin` (enqueues the job after its transaction
  commits), `GenerateTrainingPlan`, `GenerateNutritionPlan` (both now
  idempotent: `find_or_initialize_by(week:)`, not `create!`),
  `ApplySubstitution`, `BuildAthlete`, `AssignPhases`, `ToggleCompletion`
  (NUTRI-024 — marks/unmarks one `Completion`; marking the last pending
  exercise auto-completes the session with `source: "auto"`, unmarking an
  exercise removes only an `auto` session completion; policies gate it via
  `#complete?` on `SessionExercise`/`Session`/`Meal`)
- `Completion` (NUTRI-024) — event table, one row per `(user, kind,
  entity_id)`, `entity_id`/`plan_id` without FK so it survives the in-place
  plan regeneration; unmark deletes the row. See
  `context/decisions/completion-events-table.md`.
- Library (NUTRI-045, private coach library on the catalog tables, see
  `context/decisions/library-on-catalog-tables.md`): `Catalogable` adds
  `belongs_to :organization/:created_by` (optional), `has_many
  :library_favorites`, scopes `global` (`organization_id IS NULL`) and
  `library_for(org)` (global published ∪ everything of `org`), `#global?`.
  **Every athlete-facing read goes through `global`**: both generators,
  `ExercisesQuery`/`RecipesQuery` defaults, `/v1` catalog `show`,
  `ApplySubstitution`, backoffice lists/search/dashboard counts and
  `catalog.rake` lookups — regression specs `library_isolation_*`. Services
  `Library::SaveItem` (create/update; recipe ingredients via
  `Library::ReplaceIngredients`, food macro change → recompute),
  `Library::DuplicateItem` (draft copy in the org, `created_by` = user,
  `copied_from_id` = source, drops `ai_origin`, recipes copy `recipe_foods`
  and recompute), `Library::DestroyItem` (false when FKs/restrict refuse →
  422), `Library::Favorites` (per user, idempotent),
  `Library::RecomputeRecipeMacros` (private recipes only; `for_food` redoes
  every private recipe using a food). Pure PORO `Nutrition::RecipeMacros`
  (`app/domain/nutrition/`): per serving Σ(food `*_100g` × `quantity_g`/100)
  / `base_servings`, nil = 0, kcal integer, grams 1 decimal; global recipes
  keep hand-entered macros. `RecipeFood` validates the food is global or of
  the recipe's org. `LibraryFavorite` (polymorphic `item`, `item_type` ∈
  Exercise|Recipe|Food, unique per user+item).
- Blocks (NUTRI-046, see `context/decisions/blocks-single-table-with-slots.md`):
  `Block` (one table, `KINDS` training_session/week/program +
  meal/nutrition_day/nutrition_week, `TRAINING_KINDS`, `NUTRITION_KINDS`,
  `RECIPE_KINDS` (meal, nutrition_day: `#recipe_leaf?`), `COMPOSITE_KINDS`
  (incl. nutrition_week); `session_type` only on training kinds;
  `organization_id` nullable (NUTRI-114: NULL = global template, with unique
  `catalog_key`; read-only, duplicable (deep copy) and appliable for
  organizations; `Block.library_for`); `status` draft|published; `source`
  manual|plan|ai; `version` counter; `kind` immutable; `SportReference`;
  `session_type` ⊆ `Sport.session_types_for(sport)`; `parent_slots`
  `restrict_with_error`). `BlockExercise` (session only; generic
  prescription columns + `metrics` jsonb with keys ⊆
  `Sport.metrics_for(block.sport)`, numeric ≥ 0, `pace`/`heart_rate_zone`
  text ≤ 20; `exercise_id` FK restrict, so `Exercise has_many
  :block_exercises, restrict_with_error`). `BlockSlot` (`CHILD_KINDS`: week
  ← session on day 0..6, program ← week/program on multiples of 7; same org,
  not itself). Services: `Blocks::SaveBlock` (create/update in one
  transaction; update reloads with lock, checks `expected_version` →
  `Blocks::StaleVersion` (409), bumps `version`; revalidates kept exercises
  when `sport` changes), `Blocks::ReplaceExercises` (array order →
  `position` 0..n-1, exercises in `Exercise.library_for(org)`),
  `Blocks::ReplaceSlots` (renumbers `position` per `day_offset`; rejects
  other-org children, cycles via `Blocks::AncestryQuery`, depth + ancestor
  levels > 4), `Blocks::DuplicateBlock` (shallow draft copy, `copied_from_id`,
  slots point to the same children), `Blocks::SaveFromSession` (plan session
  → `source: plan` session block; sport = param or client profile sport;
  `session_type` = session `type` if in the sport vocabulary; `rpe` →
  `metrics.rpe` when allowed). Pure PORO `Blocks::Schedule`
  (`app/domain/blocks/`, Node/Slot `Data` values): `entries` [{ day_offset,
  session_block_id, position }], `length_days` (session 1, week 7, program =
  max child offset + length rounded up to weeks), `depth`, `MAX_DEPTH` 4 →
  `TooDeep`; the tree comes from `Blocks::TreeQuery` (one query per level).
  `Sport.metrics_for` (also used by `Exercise` now) / `Sport.session_types_for`
  (no or unknown sport → closed vocabulary).
- Nutrition blocks (NUTRI-047, see
  `context/decisions/nutrition-blocks-leaf-days-totals-on-read.md`):
  `BlockRecipe` (meal/nutrition_day only, else `not_nutrition`; `servings`
  > 0 and ≤ `MAX_SERVINGS` 50; `meal_type` ∈ `Meal::TYPES`, required in a
  nutrition_day; `time` `Meal::TIME_FORMAT`; `recipe_id` FK restrict →
  `Recipe has_many :block_recipes, restrict_with_error`, so
  `Library::DestroyItem` refuses → 422). `BlockSlot` `CHILD_KINDS` adds
  nutrition_week ← nutrition_day on 0..6, one day per `day_offset`
  (`day_taken`). `Blocks::Schedule#length_days`: meal/day 1, nutrition_week
  7. Pure POROs in `app/domain/nutrition/`: `Nutrition::BlockTotals` (rows
  `{ id, servings, meal_type, time, macros }` → `totals`, `row_totals`,
  `meals` grouped by meal_type in first-appearance order, `complete?` false
  when a recipe has no kcal; `.week(days)` sums days, `daily_average` over
  the days present, `days_count`; unrounded `raw`, rounded at the edge:
  kcal integer, grams 1 decimal), `Nutrition::ScaleServings` (factor =
  target / current kcal, servings × factor rounded to 0.01, floor 0.01;
  kcal ≤ 0 → `NoKcal`), `Nutrition::BlockDiet` (`diet_tags` = each of
  `Profile::DIET_PREFS` every recipe satisfies via `Rules::RecipeFilter`,
  `allergens` = sorted union). Totals are computed on read, never stored.
  NUTRI-052: `Nutrition::BlockTarget` (`normalize`/`errors`/`scale`; kcal
  100..10_000 integer, grams 0..1_000 one decimal) and
  `Nutrition::TargetDeviation` (`{ key => { actual, target, diff, percent,
  level } }`, level ok ≤ 5 % / warn ≤ 10 % / off — provisional bands).
  Services: `Blocks::ReplaceRecipes` (array order → `position`, missing
  servings → 1, recipes in `Recipe.library_for(org)`), `Blocks::SaveBlock`
  (all kinds; `check_rows_fit_kind`), `Blocks::DuplicateBlock` (copies
  recipe rows; `recipe_servings:` override used by scaling),
  `Blocks::ScaleBlock` (`TARGET_RANGE` 100..10_000; default draft copy
  named `blocks.scaled_name` "%{name} · %{kcal} kcal" truncated to 120;
  `in_place` locks, checks `Blocks::ExpectedVersion`, bumps `version`; week
  or training → `kind` not_supported, no kcal → `recipes` no_kcal),
  `Blocks::SaveFromPlanDay` (one row per meal of the plan day, servings nil
  → 1, `meal_type` = meal type, `time` = client's `resolved_meal_times`,
  ordered by that time; sport = param or profile sport; `source: plan`;
  day outside 1..7 → `plan_day_outside_week`, no meals → `empty_plan_day`),
  `Blocks::ExpectedVersion` (optimistic lock check shared by `SaveBlock`
  and `ScaleBlock` → `Blocks::StaleVersion`).
- Client calendar (NUTRI-048, see
  `context/decisions/calendar-operations-log-with-snapshot-undo.md`):
  `PlanOrigin` concern (`origin` engine|coach|ai + `source_block`) on
  TrainingPlan/NutritionPlan/Session/Meal; `PlanListOrder#current_first`;
  sessions/meals ordered by `day, position`; `Session::ALL_TYPES` = engine
  types ∪ `Sport::SESSION_TYPES`. `CalendarOperation` (`KINDS`
  apply/copy/move/reapply/engine_draft, `payload` created/removed/moved/
  options, `undone_at`). Pure POROs (`app/domain/calendar/`):
  `Calendar::WeekGrid` (date → 7-day window: covering plan, else grid
  anchored on latest plan of the type, else other type, else ISO Monday),
  `Calendar::Tiling` (repeat every `length_days` up to `until`, weekdays,
  max 364 days), `SessionDraft`/`MealDraft`. Services (`app/services/
  calendar/`): `ApplyBlock`, `CopyRange`, `MoveItem`, `EngineDraft` (via
  `GenerateTrainingPlan#draft` / `GenerateNutritionPlan#draft`, no persist),
  `UndoOperation` + `Revert`, `ReapplyOperation`, `EditSession`, `EditMeal`,
  `DeleteItem`; helpers `BlockExpansion` + `BlockCopy` (block → drafts,
  snapshot), `BlockChecks` (allergen → blocked/422, diet/sport → warnings),
  `Writer` (only writer of dated rows; replace never removes completed rows),
  `PlanWindows` (find/create plan, `week` = max + 1, targets from
  `NutritionTargets`), `Snapshot` (dump/restore with original ids),
  `ClientLock` (row lock on the link; `dry_run` = savepoint rollback).
- Queries: `ExercisesQuery`, `RecipesQuery`, `ProgressQuery`,
  `ComplianceQuery` (NUTRI-025 — builds per-day facts from plans + completions
  and feeds the pure `Rules::Compliance`; merged by `ProgressQuery` as
  `compliance`, always the last 8 ISO weeks, independent of `from`/`to`;
  provisional rule in `motor-reglas.md` §3.5),
  `BackofficeSearchQuery`, `DayIntakeQuery` (NUTRI-024 — consumed vs target
  per plan day from the **current** recipe of marked meals × servings),
  `Library::ItemsQuery` + `Library::ExercisesQuery/RecipesQuery/FoodsQuery`
  (NUTRI-045, org library filters; NUTRI-052: `RecipesQuery` `meal_type` =
  recipes tagged with it **or with no `Recipe::MEAL_TAGS` tag**, unknown →
  none; `Recipe::MEAL_TAGS` = `Meal::TYPES` join `Recipe::TAGS`),
  `Library::SearchFilters` (shared
  `by_name` unaccent / `list` / `contains_all` helpers), `BlocksQuery`
  (NUTRI-046, org block filters + `items_counts`), `Blocks::TreeQuery`,
  `Blocks::AncestryQuery`, `Blocks::SessionsInReachQuery` (plan sessions of
  the org's clients in the user's `view_clients` reach, link not `invited`),
  `Blocks::NutritionPlansInReachQuery` (NUTRI-047, nutrition plans of those
  same clients), `Blocks::NutritionQuery` (NUTRI-047, batched: weeks' day
  slots + recipe rows + recipes with allergens in three queries whatever the
  number of blocks → `summaries`, `rows(id)`, `totals(id)`),
  `Blocks::DraftNutrition` (NUTRI-052, totals of an unsaved meal/day/week
  from editor rows via `Blocks::DraftInput`, same row mapping as
  `NutritionQuery` so draft == saved; out-of-reach recipes/days ignored;
  `for_block(block)`; `deviation` vs the target, of the totals or the week's
  daily average),
  `ClientCalendarQuery` (NUTRI-048, a client's dated sessions/meals between
  two dates + completed ids + `undo_available?`)

## Dependencies
- PostgreSQL tables: users, admins, profiles, injuries, goals, phases, sports, exercises,
  foods, recipes, recipe_foods, training_plans, sessions, session_exercises,
  nutrition_plans, meals, checkins, adjustments, measurements, substitutions,
  completions, organizations, memberships, invitations, coach_clients,
  coach_client_assistants, library_favorites, blocks, block_exercises,
  block_recipes, block_slots, calendar_operations
- Redis + Sidekiq (background jobs) · Stripe (payments) · Sentry (errors)

## Catalog seed (`lib/tasks/catalog.rake`)
- `catalog:sports` / `catalog:foods` / `catalog:exercises` / `catalog:recipes`
  / `catalog:templates` / `catalog:seed` (aggregate, `sports` first;
  `exercises` also depends on `sports`) — idempotent (`find_or_initialize_by`; sports via
  `SportCatalog.sync!`), hand-curated data, `status: "published"`. Invoked
  unconditionally from `db/seeds.rb` (not dev-only) so any environment
  running `db:seed` gets a catalog the plan generators can use. Lookups are
  scoped to `global` (NUTRI-045), so a private item with the same name is
  never overwritten. 11 sports,
  ~66 foods, ~115 exercises (72 strength: 2 variants per
  level×equipment×muscle group; at least 3 samples each for boxing, padel,
  hyrox, crossfit, cycling, swimming, with `metrics`), ~59 recipes (kcal
  90-644), all tagged with their meal slots. NUTRI-027's additions and all the
  `instructions` live in `lib/catalog/{recipe,exercise}_data.rb`;
  instructions are only filled when blank, so admin edits survive. Recipes and
  exercises get a photo from the verified Unsplash pool (`CatalogImagePool`,
  9 photos, 16:9 1600×900): mapping is deterministic by recipe tags /
  exercise type + equipment (`mobility` and `technique` share the
  strength/mobility photo), refreshes `stock` rows and never overwrites
  `own`/`ai`. Requires
  `db:seed` in every environment; `db:prepare` does not populate photos.
- Verified end-to-end (real seed + real service, not factories) in
  `spec/services/generate_*_plan_seed_spec.rb` — see
  `context/decisions/e2e-specs-against-real-seed.md`.

## Multisport catalog and global templates (NUTRI-114)
- Content in `db/catalog/exercises/<sport>.yml` (`Catalog::ExerciseLoader`, by
  global name, `status`/`engine_candidate` set only on creation, steps only
  when blank) and `db/catalog/templates/<sport>.yml` + `nutrition.yml`
  (`Catalog::TemplateLoader`, by `blocks.catalog_key`, idempotent, never
  deletes, all-or-nothing). Both run in `catalog:seed`. PROVISIONAL until the
  expert validates (`motor-reglas.md` §5 point 13).
- `exercises.engine_candidate` (default true): `GenerateTrainingPlan` only
  prescribes those; YAML exercises are `false`.
- `GET /v1/.../blocks?origin=organization|global|all` (default organization);
  blocks serialize `origin`. Global draft or another org's block → 404;
  update/destroy of a global → 403; duplicate deep-copies the tree as drafts;
  `scale` of a global makes an own copy (`in_place` → 403).
- Panel: library tab `/admin/panel/library/templates` (sport, kind, search;
  `LibraryTemplatesController`, `BlockPreview` read-only previews, «Duplicar en
  mis bloques»), sport filter and templates link in `/admin/panel/blocks`,
  templates group in the calendar apply dialog (side panel stays own-only).
- Decision: `context/decisions/global-block-templates.md`.

## Notes
- `ProcessCheckin` is the AR↔domain bridge: persists the check-in, builds the
  context from recent history (weight trend, weeks in deficit, hysteresis,
  `current_phase` from the profile's active `Goal`'s `Phase` covering today),
  runs the engine, stores the `Adjustment` — all in one transaction, then
  enqueues `RegenerateWeeklyPlansJob` *after* the transaction commits
  (NUTRI-021).
- Rules-engine values are **provisional defaults** pending validation by the
  expert partner (checklist §5 of `docs/05-reglas/motor-reglas.md`).
- Substitutions overwrite the plan row **and** log a `Substitution` event — that
  preference signal feeds the MVP 3 AI and must never be dropped.
- The global catalog has no public CRUD; it is populated from the admin or
  from `lib/tasks/catalog.rake` (seed/demo data). Organizations' private
  items have their own CRUD (coach library, NUTRI-045), and so do their
  reusable blocks (NUTRI-046). Applying a block to a client (NUTRI-048) is a
  snapshot: editing the block later changes nothing until an explicit reapply.
- `CatalogImage` concern (Recipe/Exercise): https-only URL ≤ 500, origin
  required when there is a photo, `placeholder` is computed, never stored;
  removing the URL clears origin and credit. See
  `context/decisions/catalog-images-stock-urls.md`.
- R11 reads `Injury` (profile-level, structured `area`), not `Checkin.discomfort`
  (unused free-text field) — see `context/decisions/data-define-shared-factory-for-defaults.md`.

## Coach review of check-ins (NUTRI-061)

- `checkin_reviews` (one per check-in of a coached client; statuses `proposed`,
  `applied`, `modified`, `discarded`, `superseded`) holds the engine proposal.
  `ProcessCheckin` creates it when the link is active and applies nothing:
  no `Adjustment`, no `RegenerateWeeklyPlansJob` until the coach decides.
  A new check-in supersedes the pending one. See
  `context/decisions/checkin-review-separate-table.md`.
- `Checkins::DecideReview` (apply / modify / discard, optional comment, row
  lock, only while `proposed` and the link is active). Limits PROVISIONAL:
  kcal -20..+20 %, volume -60..+30 %. Policy `CheckinReviewPolicy` (`assign_plans`
  decides, assistants read, out of reach is 404).
- `engine_plans` on: apply/modify create the `Adjustment`; every decision enqueues
  `RegenerateWeeklyPlansJob(user, checkin_id:)`. `engine_plans` off:
  `Calendar::ApplyAdjustment` scales the next 7 days (tomorrow..today+7) as a
  `CalendarOperation` of kind `adjustment`; `Calendar::Revert` restores the
  snapshot; the review stays decided.
- `ManageCoachClient` unlink turns pending reviews into `discarded` and
  regenerates plans after commit.
- Athlete API: `POST/GET /v1/checkins` carry `review` (`CheckinReviewSerializer`),
  null for solo athletes and while pending/superseded it hides the proposal.
- Panel: `/admin/panel/checkins` (inbox, `CheckinInboxQuery`) and `/:id`; the
  decision radio is `decision` (Rails reserves `params[:action]`). Nav badge and
  dashboard/client file links. i18n in `panel_checkins.{es,en}.yml`.
- Screenshots seed: the coach decision has no API, so `tools/screenshots/seed.mjs`
  posts the /admin form (cookie + CSRF) to decide Nuria Gil's check-in.

## Notifications: Notify, mailer and jobs (NUTRI-059)

- `Notify.call(user:, kind:, payload:, dedupe_key:)` is the only emission point.
  Per channel it reads `NotificationPreference` (table `notification_preferences`,
  absent row = default from the PORO `NotificationCatalog`): in_app ->
  `Notices::Create` (idempotent by `dedupe_key`), email -> `NoticeMailer`
  (`deliver_later`), push -> `Notify::PushChannel` (hook, no-op until NUTRI-038).
  A repeated call with the same `dedupe_key` sends no email/push.
- `Notify::ToCoach` / `Notify::ToClient` resolve the recipients (coach, org
  members that reach the client) for the services that emit: `ProcessCheckin`,
  `SaveSessionFeedback`, `InjuriesController`, `AcceptClientInvitation`,
  `Calendar::*`, `Checkins::DecideReview`, `RegenerateWeeklyPlansJob`.
- Coach kinds: `checkin_received`, `session_completed`, `session_skipped`,
  `injury_reported`, `client_inactive`, `invitation_accepted`; `message_new` and
  `generation_done` have no emitter yet. `NoticeText` renders title/body for the
  panel and the emails (`config/locales/notifications.{es,en}.yml`).
- Jobs (`config/initializers/sidekiq_cron.rb`): `CoachDailyDigestJob` 08:00
  Europe/Madrid (one email with the unread notices of the last 24 h, only if
  `daily_digest` email is on) and `ClientInactivityJob` (daily; 5 days with no
  completion or check-in; dedupe per client per day).
- Mail: `letter_opener` in development (`backend/tmp/letter_opener`); production
  by ENV `SMTP_ADDRESS`, `SMTP_PORT`, `SMTP_USERNAME`, `SMTP_PASSWORD`,
  `MAILER_FROM`, `APP_HOST`; without `SMTP_ADDRESS` the email is only logged.
- API: `GET/PUT /v1/notification_preferences` (all-or-nothing PUT, 422 on unknown
  kind/channel). Panel: `/admin/panel/notices` (list, read all) and
  `/admin/panel/notification_preferences` (kind x channel table, also linked from
  Ajustes); nav badge with unread count. i18n `panel_notices.{es,en}.yml`.
- Manual: `entrenador/avisos.md`, `cliente/avisos.md`; screens
  `entrenador-avisos`, `entrenador-avisos-preferencias`, `cliente-avisos-preferencias`.

## Coach-client messages (NUTRI-060)

One `conversations` row per `coach_clients` link, `messages` with an optional
`session_id` / `meal_id` anchor; read state is `coach_read_at` / `client_read_at`
on the conversation. Services in `app/services/messages/` (send, read) emit the
`message_new` notice (deduped per conversation). API: client `/v1/conversation`,
coach `/v1/organizations/:org/clients/:id/conversation`, inbox
`/v1/organizations/:org/conversations` (contract section 15). Panel:
`/admin/panel/messages`, `/admin/panel/clients/:id/conversation` (`?session_id=` /
`?meal_id=`), Stimulus `message_poll`, «Comentar» in calendar cards. Gotcha: after
adding Tailwind classes run `bin/dev exec web bin/rails tailwindcss:build`, or the
thread renders unstyled in dev.
- Manual: `entrenador/mensajes.md`, `cliente/mensajes.md`; screens
  `entrenador-mensajes*`, `cliente-mensajes`. The screenshot seed creates the
  conversation for Nuria Gil (follow-ups capped at 8 messages).

## AI generation of library items (NUTRI-055)

Models `AiGeneration` (kind exercise|recipe, status queued|running|succeeded|
partial|failed, `item_ids`, `rejected`, `error_code`; `organization_id` null =
staff/global) and `AiUsage` (tokens + estimated cost; base of the quota);
`organizations.ai_monthly_token_limit`. Services in `app/services/ai/`:
`Brief` (validated request), `StartGeneration` (quota check + enqueue),
`AiGenerationJob` -> `RunGeneration` (client call, `Validators`, `SaveItems` /
`SaveDraft`, `RecordUsage`, `generation_done` notice), `Client` /
`AnthropicClient` / `FakeClient`, `CandidateFoods`, `Prompts`, `Quota`,
`Config` (`config/ai.yml`, `AI_MODEL`, `AI_MONTHLY_TOKEN_LIMIT`); pure
`Ai::RedLines` in `app/domain/ai/`. `AiGenerationPolicy` (`generate_ai` cell).
No `/v1` endpoints. Panel: `/admin/panel/ai` and «Generar con IA» in both
library tabs; staff: `/admin/ai_review` (global generation, Publicar /
Descartar). Gotcha: without a Sidekiq worker in dev a generation stays
`queued`; run `AiGenerationJob.perform_now(id)` from `bin/rails runner`.
Decision: `context/decisions/ai-generation-adapter-and-validation.md`.
- Manual: `entrenador/ia.md`, `staff/revision-ia.md`; screens `entrenador-ia*`,
  `entrenador-biblioteca-ia`, `staff-revision-ia*`. The screenshot run needs
  demo generations created by hand (see `tools/screenshots/README.md`).

## AI generation of blocks (NUTRI-056)

`ai_generations.kind` also takes `training_session|training_week|
training_program|nutrition_day|nutrition_week` (`AiGeneration::BLOCK_KINDS`,
count 1, organization only); new columns `block_id` (FK, nullify) and
`warnings` (jsonb). Services in `app/services/ai/`: `BriefBlockFields` and
`ClientFacts` (optional client, name/email never sent), `BlockContext` /
`CandidateExercises` / `CandidateRecipes`, `Prompts::Blocks` (+ `BlockRules`,
`BlockSchema`), `Validators::BlockPlan` (rows, tree, new items, warnings),
`ScaleDay` (kcal), `SaveBlockPlan` (one transaction, `source: "ai"`, drafts),
`FakeBlockPlan` for the fake client; `Config.model_for(kind)` (`AI_BLOCK_MODEL`,
default `claude-sonnet-5-5`). Panel: block kinds and client select in
`/admin/panel/ai`, «Generar con IA» on `/admin/panel/blocks`, «IA» badge on AI
blocks. No `/v1`. Gotcha: staff form keeps item kinds only.
Decision: `context/decisions/ai-block-generation-plan.md`.
- Manual: `entrenador/ia.md` (section «Generar bloques con IA»); screens
  `entrenador-ia-bloques`, `entrenador-ia-dieta`, `entrenador-ia-bloque-resultado`,
  `entrenador-bloques-ia`, `entrenador-bloque-ia` need demo generations made by
  hand (see `tools/screenshots/README.md`).

## Image styles and previews (NUTRI-057)

Active Storage is enabled (uuid ids, Disk `:local`/`:test`, no analyzers or
variants; direct uploads answer 404, `config/initializers/active_storage.rb`).
`image_styles` (`organization_id` null = global; provider fal|openai|fake,
model from `config/images.yml`, prompts, aspect ratio, `style_url`, seed,
`reference_images`, one `active` per scope + kind via partial unique indexes;
`ImageStyle.effective_for(org, kind)` → org, else global, else nil) and
`image_generations` (previews: sample, provider actually used, prompt, seed,
status queued|running|succeeded|failed, `estimated_cost_usd`, `image`).
Services in `app/services/images/`: `Config`, `Provider.choice/build` (real
only with `FAL_KEY` / `OPENAI_API_KEY` outside test, else `FakeProvider`, a
Zlib PNG), `FalProvider`, `OpenaiProvider` over `Http`, `PromptBuilder`,
`SaveStyle`, `StartPreview`, `RunPreview` (never raises), `ImagePreviewJob`;
`AiGenerationSweepJob` also times out stale previews. Policy
`ImageStylePolicy` (`configure_organization`). Screens: panel
`/admin/panel/settings/image_styles` (owner) and staff `/admin/image_styles`
(global) over shared partials in `app/views/backoffice/images/`. No `/v1`.
Decision: `context/decisions/image-provider-adapter-and-styles.md`.
- Manual: `entrenador/estilos-imagen.md`, `staff/estilos-imagen.md`; demo
  styles for the screenshots are made by hand (`tools/screenshots/README.md`).

## Item images with AI (NUTRI-058)

Builds on the styles above. `image_generations` gains `purpose`
(`preview`|`item`), `batch_id`, `review_status` (null for previews; `pending`,
`approved`, `discarded`), `variation_note` (≤ 200), `attempts`, `reviewed_at`;
`sample` (Recipe/Exercise) is the target item. `ai_usages.image_generation_id`
and `organizations.image_monthly_budget_usd` are new. Services in
`app/services/images/`: `StartItem` (one generation, optional variation note,
fresh random seed when the style has none), `StartBatch` (`.estimate` /
`.call`; items of the list's filter with no `image_url`, no unfinished
generation and no pending draft; `CAP` 50; stops when the budget runs out),
`RunGeneration` (shared with `RunPreview`; never raises; stores the PNG and
writes the `ai_usages` row via `RecordUsage`), `Approve` (sets `image_url` to
the permanent `rails_blob_url`, `image_origin: "ai"`, `image_credit`, discards
the other pending drafts; the old image is never deleted), `Discard`, `Quota`
(budget in USD: `ImageGeneration.monthly_cost_usd` of queued + running +
succeeded vs `image_monthly_budget_usd` or `Images::Config.monthly_budget_usd`;
no organization = unlimited), `Access` (generate = `generate_ai` matrix cell,
assistant only drafts; review = `LibraryItemPolicy#update?`, staff only global
items). `ImageItemJob` retries a transient `ProviderError` 2 times (30 s, via
`attempts`) then fails; `AiGenerationSweepJob` times out stale ones. Query
objects in `app/queries/images/`. Screens (no `/v1`): item panel «Imagen con
IA», batch action of the library lists and «Borradores de imagen», in the panel
(`/admin/panel/library/images`, `.../:kind/images/batch/new`) and staff
(`/admin/item_images`, `/admin/:kind/images/batch/new`), over partials in
`app/views/backoffice/images/_item_*` and locale `item_images.{es,en}.yml`.
A style with item images cannot be destroyed
(`ImageStyle#refuse_with_item_images`), only deactivated. Style screens read
`image_generations.previews`, never all of them; `ImageGeneration.reviewable` is
what the drafts screens list. Gotchas: `rails_blob_url` needs `action_mailer.default_url_options` host; the
athlete API needs no change (`image_url` was already serialized); Sidekiq
`worker` must be up in dev or generations stay `queued`; the `AI_MONTHLY_TOKEN_LIMIT`
quota does not count images. Decision: `context/decisions/item-images-drafts-and-usd-budget.md`.
- Manual: `entrenador/imagenes-ia.md`, `staff/imagenes-ia.md`; screens
  `entrenador-imagenes-*` / `staff-imagenes-*` need demo drafts made by hand
  (`tools/screenshots/README.md`).

## Last update: 2026-12-18 — NUTRI-039 (plan PDF and bounded job retries)

## Session feedback and substitution lock (NUTRI-054)

- `PUT|DELETE /v1/sessions/:id/feedback` (owner only, else 404):
  `SaveSessionFeedback` / `ClearSessionFeedback` over `session_feedbacks`.
- Sessions and meals carry `allow_substitutions` (copied from the block);
  `ApplySubstitution` answers 422 when locked. Contract §`docs/03-api`.
- Athlete plan payloads add `skipped`, `feedback`, exercise `prescription`
  (translated strings) and meal `kcal` (× servings). The coach sees feedback on
  the client file («Sesiones recientes») and the calendar.

## Demo data (NUTRI-065)

- `bin/rails demo:seed` / `demo:clear` (`lib/tasks/demo.rake`, `app/services/demo/`,
  texts in `config/locales/demo.es.yml`). Builds the org "Nutriforma Demo Coaching":
  owner@ (Elena Marín), coach@ (Pablo Ibáñez), assistant@ (Marta Soler) and seven
  athletes `client.{gym,gym_fat_loss,padel,padel_match,boxing,hyrox,trail}@demo.nutriforma.dev`;
  password `demopass123` (`Demo::Accounts::PASSWORD`). All are coach-planned (NUTRI-115):
  `Accounts::CLIENTS[:template]` is the `catalog_key` of a global week of their sport, applied
  for 8 weeks. A missing template loads the catalog, else `Demo::Error`. `demo:seed` leaves the
  retired `client.{running,strength}@` accounts (without coach); `demo:clear` removes them.
- Idempotent. `Demo::Guard` blocks it in production unless `APP_ENV=staging`.
  `clear` removes only the orgs owned by owner@ (never matched by name) and the
  fixed demo emails, incl. `invited.client@` (the pending invitation). It raises
  `Demo::Error` and removes nothing when a non-demo user has the demo library in a plan.
- `Demo::SeedAthlete` (NUTRI-030), run by the same two tasks: athlete@ (Álex Moreno), no coach or
  organization, 8 weeks through the real engine (plans, 7 check-ins, ticked exercises and meals,
  weigh-ins, dated goal, one swapped dinner). `ClearCoachOrganization` removes it too: it may have
  joined the demo organization, and its plans would block the cleanup.
- Docs: `README.dev.md`, `docs/manual/entrenador/panel.md` ("Probar el panel con datos de demo");
  `tools/screenshots/run.sh` runs `demo:seed` and captures the panel's overview
  screens as `demoOwner`; the `manual.*` accounts stay for exact-state screens.

## Plan PDF and job retries (NUTRI-039)

- `PlanPdf::Request.parse!` (dates, `include` = all|training|nutrition, `max_days`) ->
  `PlanPdf::Document.call(client:, request:)` (reads AR, plain data: header, days,
  meals, totals, shopping list) -> `PlanPdf::Renderer.call(document)` (Prawn, A4, no AR;
  Barlow in `app/assets/fonts/pdf/`). Errors are `PlanPdf::Error` (texts in
  `plan_pdf.{es,en}.yml`); nothing planned in the range is an error, no file.
- Overlap: per date and kind the covering plan is the latest `starts_on`, then `created_at`;
  engine items of the others are left out, coach items never. A meal with one of the
  client's allergens is printed as "not included: contains X" and left out of totals and
  shopping list.
- `GET /v1/plans/pdf` (`V1::PlanPdfsController`, `PlanPdfPolicy`): 7 days at most, defaults
  to the current week in `X-Time-Zone`, 422 with `{ error }`.
- Panel: `Backoffice::Panel::PlanExportsController` (`new`, `create`, `show`, `download`;
  `PlanExportForm`), up to 92 days, policy `ClientCalendarPolicy#show?` through
  `ClientCalendarScope` (assistant included; link scoped first -> 404). `PlanExports::Create`
  renders inline up to `PlanExport::INLINE_DAYS` (7), otherwise enqueues `PlanExportJob`;
  `PlanExports::Render` fills the Active Storage `file`. Served with `send_data` after the
  policy check and `no_store`, never a signed blob URL. Table `plan_exports`
  (`docs/02-datos/esquema-bd.md`), expires after 7 days.
- `PlanExportJob` notifies the requester with `plan_export_ready` (coach only, in-app on, email
  off; none in support mode or if access was lost). `PlanExportSweepJob`, cron daily 04:00
  Europe/Madrid: destroys expired exports (and files) and fails stuck ones (`timed_out`, 1 h).
- `BoundedRetries` (`app/jobs/concerns/`): `retry_on StandardError`, polynomial wait, 5
  attempts, then log + `Sentry.capture_exception` and `on_retries_exhausted`; `RecordNotFound`
  is discarded. Included by `RegenerateWeeklyPlansJob` (which now takes `checkin_id:` from
  `ProcessCheckin`, so a late retry keeps its week), `PlanExportJob`, `PlanExportSweepJob`.
- Gems: `prawn` 2.4 (pinned by `bigdecimal`/`ttfunk`), `prawn-table`, `matrix`; rebuild dev
  images (`bin/dev build`). Decision: `context/decisions/plan-pdf-with-prawn.md`.
- Gotcha: exports made by the screenshots tool are real rows; delete them after a run.
- Manual: `entrenador/calendario.md` (Exportar PDF), `cliente/hoy.md`; screens
  `entrenador-exportar-pdf*`, `entrenador-pdf-plan`, `cliente-hoy-pdf`.
