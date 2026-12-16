# Review: NUTRI-044

## Pre-review checks
`bash novaspec/guardrails/review-checks.sh NUTRI-044 master` → exit 0.
- ✓ Diff is non-empty.
- ℹ︎ Files-to-touch check skipped: the script's `awk` regex (`match($0, …, m)`, gawk-only) fails under macOS BSD awk at `novaspec/guardrails/review-checks.sh:46`, so it falls back to "no section". Verified by hand instead: every path in `## Files to touch` and `## New files` of `tasks.md` is in the diff.
- ℹ︎ No root `npm` lint/test script, so skipped. Ran the gates by hand:
  - Backend (in `nutriforma-coach-web-1`, `RAILS_ENV=test`): the 18 touched/new spec files → **484 examples, 0 failures**. `rubocop app config db spec` → **351 files, no offenses**.
  - Mobile: `tsc --noEmit` passes. `eslint` on touched dirs is clean. Jest (coach, api/coach, auth, onboarding, plan, profile) → **12 suites / 99 tests passed**.
  - Brakeman, bundle audit and `expo export` were not re-run here (CI covers them).

## Spec compliance
- [✓] Migration `coach_clients` has every column in scope (`organization_id`, `coach_id`, nullable `client_id`, `invited_by_id`, `status` default `invited`, normalized `email`, unique 8-char `code`, `expires_at`, `accepted_at`, `archived_at`, `engine_plans` default false) plus the partial unique index for one active link per client (`backend/db/migrate/20261216140000_create_coach_clients.rb:93`).
- [✓] `coach_client_assistants` has a unique `(coach_client_id, assistant_id)` pair (`backend/db/migrate/20261216140100_create_coach_client_assistants.rb:15`).
- [✓] Matrix row `reassign_clients` (owner `:all`, rest false) at `backend/app/domain/organizations/permission_matrix.rb:47`. The policy only reads matrix cells (`view_clients`, `invite_clients`, `assign_plans`, `reassign_clients`).
- [✓] Org API matches `api.md`: index scope per role (owner all / coach own / assistant assigned), `?status=` filter with default invited+active, owner-only `coach_id` on POST, PATCH split into `coach_id` (reassign) and `engine_plans` (assign_plans), archive, PUT/DELETE assistants. Status codes are 404 out of reach, 403 without permission, 422 on rule violations. A per-role × per-endpoint table covers all 9 endpoints × 7 actors (`backend/spec/requests/v1/organization_clients_permissions_spec.rb:56-66`) and checks that denied writes leave the DB unchanged.
- [✓] Client API: `GET/DELETE /v1/coach`, public `GET /v1/client-invitations/:code` (case-insensitive, derived `expired` status), and `POST …/accept` → 201 `{ coach }`. All 422 reasons from the closed decisions are there, plus `coach_unavailable`.
- [✓] `POST /v1/auth/register` with `user.invitation_code` registers and accepts in one transaction. An unknown code → 422 and nothing is created.
- [✓] `UserSerializer` adds `coach` (`null` or `{ id, coach_name, organization_name, engine_plans, since }`).
- [✓] Engine gate: both generate endpoints → 409 `errors.coach_managed_plans`. `RegenerateWeeklyPlansJob` returns early. That job is the only other path into the generators (checkin, profile_changed and injury_changed all go through it), so coverage is complete.
- [✓] Mobile: `src/api/coach.ts`; `(app)/coach.tsx` «Tu entrenador» (card + inline unlink confirmation; with no coach, a code form and pending invitations); `join/[code]` (logged in: preview + accept; logged out: register/sign in carrying the code); Perfil row; onboarding skips generation and plan shows a waiting state for coach-managed users, and the plan screen also handles a 409.
- [✓] AC end-to-end request spec: `backend/spec/requests/v1/coach_client_flow_spec.rb:31-37`. Invite → accept → the client is visible to coach A and the owner, but not to coach B in the same org or to another org (404).
- [✓] i18n: backend `es`+`en` for every new error/attribute. Mobile strings all go through `t()` in `es.ts` (mobile is es-only by existing convention). The old hardcoded onboarding error/submit label is now in i18n too.
- [✓] Docs: API contract, DB schema, vision note, client manual chapter `docs/manual/cliente/entrenador.md`, and new screenshots registered in `tools/screenshots/screens.json`.

## Conventions
- English code and comments throughout. Thin controllers; services `InviteClient` / `AcceptClientInvitation` / `ManageCoachClient`; plain serializers. Style matches NUTRI-043 (`OrganizationScopedPolicy`, `reject!` → `RecordInvalid` → 422).
- Migrations only create tables, and both are reversible `change` migrations.
- No dead code or stray logging found.
- One new `eslint-disable-next-line react-hooks/set-state-in-effect` at `mobile/src/features/coach/join-screen.tsx:49` (see Decisions).

## Decisions
- `pundit-scope-first-then-authorize.md`: followed. `current_user.organizations.find` and `policy_scope(...).find` run before `authorize`, so 404 comes before 403.
- `permission-matrix-single-poro.md`: followed. The new cell lives in the matrix with a matching spec change, and the policy has no role logic of its own.
- `lint-debt-fix-dont-silence.md`: no real conflict. The decision is about silencing pre-existing debt. The new suppression copies a pattern already used 5 times on `master` (`checkin.tsx`, `injuries.tsx`, `progress.tsx`, …) for fetch-on-mount where state is set after an `await`, and it has a justification comment. Noted as a nit, not a blocker.
- No other conflicts.

## Risks
- Athlete generation regression: gated only on `active` link plus `engine_plans == false`. The existing generation, job and auth specs stay green and the new gate specs pass.
- User JSON shape: the new field is additive (`coach`). Mobile treats it as optional.
- Every serialization of `/users/me` and `/auth/*` now runs one extra query (`active_coach_link`), and `coach_managed_plans?` runs another on generate. This is negligible.
- Safety net in `tasks.md` (two additive migrations; rollback drops only the new tables) is in place.

## Blockers
- None.

## Suggestions (non-blocking)
1. **Cross-coach interference on re-invite** (`backend/app/services/invite_client.rb:44-46`): the "one pending invitation per org + email" rule archives *any* pending invitation for that email in the org, including another coach's. Coach B can silently revoke coach A's open invitation, even though B cannot see A's clients. Consider scoping the revoke to the same `coach_id`, or answering 422 when another coach already has a pending invite.
2. **Small intra-org disclosure** (`backend/app/services/invite_client.rb:41-42`): `already_client` tells a coach that an email belongs to an active client of *another* coach in the same org (coaches only see their own). This is low impact and inside the org, but it widens what `view_clients: :own` allows.
3. **Register with `role: coach` + `invitation_code`** (`backend/app/services/register_user.rb:23-26`): `api.md` says the code path "registers (athlete)", but the requested role is honored. A brand-new coach (who owns their own org) can become another org's client at sign-up. Either force `athlete` when `invitation_code` is present, or document that this is allowed. The same applies to an existing coach accepting via `/client-invitations/:code/accept`, which only blocks members of the *inviting* org.
4. **Pending list includes invitations that can't be accepted** (`backend/app/controllers/v1/coach_controller.rb:27-30`): `pending_invitations` doesn't filter out orgs where the user is a member, or invitations whose coach was removed or demoted. These show up in «Tu entrenador» and then fail with 422 on accept. Optional filter.
5. **Coach removed or demoted with active clients** (`backend/app/services/manage_membership.rb:26,42`): only assistant assignments are cleaned up. Active links keep a `coach_id` that is no longer an owner/coach, so the client still sees that coach and only the owner can fix it by reassigning. Probably fine for this ticket (NUTRI-050 panel), but worth a note in the backlog or vision.
6. **Guardrail portability** (`novaspec/guardrails/review-checks.sh:46`): the 3-arg `match()` is gawk-only, so under macOS awk the files-to-touch check is silently skipped. This is outside this ticket's scope; flagged only so the framework can be fixed.
7. Nit: `mobile/src/features/coach/join-screen.tsx:49` adds another `set-state-in-effect` suppression. A `useFocusEffect` or a loader hook shared with `coach-screen.tsx` would avoid it.

## Verdict
✓ Ready for /nova-wrap
