# NUTRI-043: Roles, organizaciones y permisos

## Story
As a coach, I want my own account, business (organization) and team with distinct roles, so that I can work with clients and staff under the permission matrix of `docs/11-plataforma-entrenador/vision.md`.

## Goal
Coach accounts, organizations, memberships (owner/coach/assistant), member invitations and a single permission matrix that later tickets (library, blocks, plans, AI) reuse.

## Context
Today the API only knows lone athletes (`User`) and staff (`Admin`). MVP 4 needs coaches and teams. All changes additive.

## Scope
### In scope
- Migrations: `users.role` (`athlete`|`coach`, default `athlete`, not null); `organizations(name)`; `memberships(user, organization, role)` unique per user+org; `invitations(organization, invited_by, email, role, token unique, expires_at, accepted_at, accepted_by, revoked_at)`.
- `POST /v1/auth/register` with `role: coach` (+ optional `organization_name`) → user + one-person org + owner membership, in one transaction. With `invitation_token` → user registers and accepts the invitation.
- Org API: `GET /v1/organizations`, `GET|PATCH /v1/organizations/:id`; `GET|PATCH|DELETE /v1/organizations/:organization_id/memberships[/:id]`; `GET|POST|DELETE /v1/organizations/:organization_id/invitations[/:id]`; public `GET /v1/invitations/:token`; authenticated `POST /v1/invitations/:token/accept`.
- `Organizations::PermissionMatrix` PORO: the 9 actions × 4 roles of the vision, returning `:all | :own | :assigned | :draft | :read_only | false`. Pundit policies (`OrganizationPolicy`, `MembershipPolicy`, `InvitationPolicy`) read it.
- `role` and `memberships` in the user JSON (`/users/me`, `/auth/*`).
- Backoffice: organizations index (search, member count) and show (members, pending invitations); link from user detail.
- i18n (es + en) for every message; docs: `docs/03-api/contrato-api.md`, `docs/02-datos/esquema-bd.md`, staff manual chapter + screenshots.

### Out of scope
- Coach billing (NUTRI-062), coach panel UI (NUTRI-050), coach↔client relation and client invitations (`coach_clients`, later ticket), sending invitation emails (notifications ticket).

## Closed decisions
- Non-member hitting any org resource → **404** (scope first, then authorize; `pundit-scope-first-then-authorize.md`). Member without permission → **403** (existing `forbidden`).
- Matrix lives in one PORO; every cell has a unit spec; implemented actions also have request specs per role. Cells for future tickets (library, plans, AI, client data) are only enforced at matrix level until those endpoints exist. *(default, provisional)*
- Members list (`GET memberships`) visible to every member; org update, member role change/removal, invitations: owner only.
- Invitations only for `coach`/`assistant` here; expiry 7 days; token via `has_secure_token`; the token is returned to the owner on create (no email yet). One pending invitation per org+email (re-invite revokes the old one).
- Accepting requires the authenticated user's email to match (case-insensitive); expired/revoked/accepted → 422; already member → 422. Accepting sets `users.role = coach` (professional account).
- An org always keeps ≥1 owner: cannot demote/remove the last owner (422). Removal destroys the membership row (runtime action, not schema).
- `role: coach` at registration is the only self-assignable role; any other value → athlete is not silently assumed: invalid role → 422.

## Expected behavior
- Normal: coach registers → org "<name>" owner; invites assistant → assistant registers with token (or logs in and accepts) → appears in memberships with role `assistant`.
- Edge: expired/revoked/used token; email mismatch; duplicate member; last owner; owner changes own role while another owner exists (allowed).
- Failure: errors as `{ "error": "..." }` via i18n.

## Success criteria
- AC flow covered by one request spec end to end.
- Every matrix cell has a passing spec; RSpec, RuboCop, Brakeman green.
- Contract and schema docs updated.

## Architectural impact
- Affected services: backend (mobile only: `role` in the `User` type).
- Referenced decisions: `pundit-scope-first-then-authorize.md`.
- Requires a new decision?: yes — permission matrix as a single PORO.

## Risks
- Registration regressions for athletes: keep existing auth specs green; default role athlete.
- Token leakage: tokens only shown to the owner and only in the create response / pending list.
