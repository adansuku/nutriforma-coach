# Review: NUTRI-043

Base: `master` · diff `git diff master...HEAD` (+ working tree: only `tasks.md` checkboxes).

## Pre-review checks
- `novaspec/guardrails/review-checks.sh NUTRI-043 master` → exit 0. Diff non-empty.
  The "Files to touch" step was skipped because the script's `awk` (gawk `match(…, m)`)
  does not run on macOS BSD awk. Checked by hand: every declared file is in the diff
  (`user.rb`, `user_serializer.rb`, `registrations_controller.rb`, `routes.rb`,
  `locales/{es,en}.yml`, `backoffice/users/show.html.erb`, `_rail.html.erb`,
  `contrato-api.md`, `esquema-bd.md`, `docs/manual/staff/`, `screens.json`, `mobile/src/api/auth.ts`).
- Gates run in the dev container: **RSpec 869 examples, 0 failures** (line coverage 94.56%),
  **RuboCop 330 files, no offenses**, **Brakeman 0 warnings**.

## Spec compliance
- [✓] Additive migrations: `users.role` (default `athlete`, not null, indexed), `organizations`,
  `memberships` (unique org+user), `invitations` (unique token). All `change`-reversible, no
  column/table removed or renamed. `schema.rb` matches.
- [✓] `POST /v1/auth/register` with `role: coach` (+ `organization_name`): user + one-person org
  + owner membership in one transaction (`RegisterUser`, `CreateOrganization`). With
  `invitation_token`: registers and accepts it. Any failure rolls everything back (spec'd).
- [✓] Only `athlete|coach` self-assignable; any other value → 422 (`User::ROLES` validation;
  `role` read as a plain value, never mass-assigned; non-scalar role → 422, not 500).
  `PATCH /v1/auth/register` cannot set `role` (spec'd).
- [✓] Org API: `GET /v1/organizations`, `GET|PATCH /:id`, memberships `GET|PATCH|DELETE`,
  invitations `GET|POST|DELETE`, public `GET /v1/invitations/:token`, authenticated
  `POST /v1/invitations/:token/accept`.
- [✓] Non-member → 404 everywhere (scoped via `current_user.organizations` /
  `current_user.memberships` before `authorize`); member without permission → 403. Nested
  ids from another org (membership, invitation) → 404. Malformed uuid → 404.
- [✓] `Organizations::PermissionMatrix`: 9 actions × 4 roles, cells identical to
  `docs/11-plataforma-entrenador/vision.md §Actores y permisos`. Unknown action raises,
  nil/unknown role → false. Every cell has a unit spec.
- [✓] Request-level permission matrix: every implemented action × {owner, coach, assistant,
  athlete, owner of another org} with exact status and i18n body, plus "denied writes leave
  the DB unchanged", unauthenticated 401 on every endpoint, and "role is per org, not highest".
- [✓] No escalation paths found: a coach/assistant cannot PATCH memberships (incl. their own)
  or invite; invitations only for `coach|assistant` (`owner` → 422); acceptance requires a
  case-insensitive email match; expired/revoked/used/already-member → 422; the token is never
  echoed in the preview or acceptance response, nor shown in the backoffice.
- [✓] Last-owner guard on demote, remove, and Devise account deletion (422), with an org-row
  lock in `ManageMembership`. Owner may demote themself while another owner exists (spec'd).
- [✓] Race safety: `AcceptInvitation` locks the invitation row (double accept → 422);
  `InviteMember` locks the org row so "one pending invitation per org+email" holds.
- [✓] User JSON carries `role` + `memberships` (`/users/me`, `/auth/*`); athlete JSON shape
  spec'd. Mobile `User` type mirrors it (optional fields).
- [✓] Backoffice: organizations index (search with unaccent, member count, owner email in one
  query), show (members + pending invitations, no tokens), rail entry, link from user detail.
- [✓] AC end to end: `spec/requests/v1/coach_onboarding_spec.rb` (coach registers → invites
  assistant → assistant registers with token / existing user logs in and accepts → appears
  with role `assistant`, no management rights).
- [✓] Docs: `contrato-api.md` §1 and §9 match the code (status codes, bodies, messages,
  flat/nested bodies), `esquema-bd.md`, `vision.md` notes, staff manual chapter
  `docs/manual/staff/organizaciones.md` + regenerated screenshots.

## Conventions
- Code and comments in English; user-facing strings all via i18n (es + en): model error
  reasons (`last_owner`, `expired`, `revoked`, `accepted`, `email_mismatch`,
  `already_member`, `invalid`), attribute names, default org name, roles, backoffice copy.
  No hardcoded user-visible text found (backoffice `show` title `"<name> · Nutriforma"`
  follows the existing `users/show` pattern).
- Thin controllers, service objects, pure PORO for the domain, query object for the
  backoffice list, plain serializers: consistent with the codebase.
- No dead code, stray prints or leftover debug.

## Decisions
- `pundit-scope-first-then-authorize.md`: respected (scope → 404, then `authorize` → 403;
  `verify_authorized` on every new API controller).
- `permission-matrix-single-poro.md` (new, written in this change): respected. Policies only
  resolve the member role and call `can?`. The two exceptions (`member?` for show/index of
  members, `preview?`/`accept?` keyed by the token) are documented in the policies and the
  proposal.
- `backoffice-erb-propio.md`: backoffice built in the own ERB backoffice, not Avo. Consistent.
- No conflicts.

## Risks
- **Global 404 body change.** `ApplicationController#not_found` now always returns the
  generic i18n `"No encontrado"` instead of the raw exception message for every endpoint.
  This is intentional (no model/id leak, i18n) and documented in the contract, and the suite
  is green, but it changes behaviour outside the ticket's endpoints.
- **A solo coach cannot delete their account** (`DELETE /v1/auth/register` → 422 while
  last owner, `registrations_controller.rb:27-28`). Documented and deferred to NUTRI-034
  (GDPR). Must be resolved there before coaches go live.
- Rollback: revert the PR, then roll back the 4 new migrations (drops only the new tables
  and `users.role`). That is destructive for any coach data created meanwhile and needs
  explicit owner authorization per CLAUDE.md.

## Blockers
- None.

## Suggestions
- `backend/app/services/manage_membership.rb:15-16,24-25`: the target membership and the
  actor's authorization are both read **before** the org lock. With crafted concurrent
  requests, the guard can use a stale in-memory `role` (e.g. a member loaded as `coach` who
  became the last owner meanwhile, so `last_owner?` short-circuits on `owner?` = false). The
  policy check (`memberships_controller.rb:17,23`) can also be stale if the actor was demoted
  concurrently. Low practical risk (it needs the same owner racing their own requests), but
  `@membership.reload` after `organization.lock!` makes the guard airtight cheaply. Ideally,
  also re-check the actor's owner role inside the lock.
- `backend/app/controllers/v1/auth/registrations_controller.rb:28`: the last-owner check
  on account deletion runs without the org lock. A concurrent "other owner leaves" plus "I
  delete my account" can leave an org with no owner. Same low risk; could reuse
  `ManageMembership`'s locking.
- `backend/app/models/user.rb:25-26`: `sent_invitations dependent: :destroy` deletes the
  inviter's invitations, accepted ones included, when they delete their account. That
  contradicts the "row kept as audit trail" intent stated in `invitation.rb`/the migration.
  Consider nullifying `invited_by_id` (needs the column nullable) or revisiting this in
  NUTRI-034.
- `backend/app/serializers/invitation_serializer.rb:26`: the public preview returns the
  invitee's email even for accepted/revoked/expired tokens. Only token holders can see it, so
  the impact is minimal; consider omitting `email` when the invitation is not pending.
- `ActionController::ParameterMissing` (e.g. PATCH membership without `role`) falls back to
  Rails' default 400 without an `{ "error": ... }` body. This pattern predates the change,
  but the contract now lists `400`. A `rescue_from` with an i18n message would align it.
- `novaspec/guardrails/review-checks.sh`: the "Files to touch" `awk` fails on macOS BSD awk
  and silently skips the check. Outside this ticket's scope, but worth a chore ticket.

## Verdict
✓ Ready for /nova-wrap
