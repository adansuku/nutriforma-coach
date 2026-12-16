# NUTRI-044: Vínculo entrenador ↔ cliente e invitaciones

## Story
As a coach, I want to invite a client (by email or short code/link) who accepts from the app, so that they become my client and only I (and my org's owner / assigned assistants) see them.

## Goal
`coach_clients` link with invite → accept → active/archived lifecycle, scoped client list per role, assistant assignment, owner reassignment, client-side "Tu entrenador", and the engine stops auto-planning coached clients unless the coach enables it.

## Scope
### In scope
- Migration `coach_clients`: `organization_id`, `coach_id`→users, `client_id`→users (null while invited), `invited_by_id`→users, `status` (`invited`|`active`|`archived`, default `invited`), `email` (nullable, normalized), `code` (8 chars, unique), `expires_at`, `accepted_at`, `archived_at`, `engine_plans` bool default false. Partial unique index: one `active` row per `client_id`.
- Migration `coach_client_assistants(coach_client_id, assistant_id→users)`, unique pair.
- Matrix: new row `reassign_clients` (owner :all, rest false). Existing cells used: `view_clients`, `invite_clients`, `assign_plans` (archive, assistants, `engine_plans`).
- Org API (`/v1/organizations/:organization_id/clients`): `GET` index (scope: owner all, coach own, assistant assigned; `?status=` filter, default invited+active), `POST` invite (`email` optional; owner may pass `coach_id`), `GET :id`, `PATCH :id` (`coach_id` → owner only; `engine_plans` → assign_plans), `POST :id/archive`, `PUT|DELETE :id/assistants/:user_id`.
- Client API: `GET /v1/coach` (active link or null + pending invitations addressed to my email), `DELETE /v1/coach` (unlink → archived), public `GET /v1/client-invitations/:code` (preview), `POST /v1/client-invitations/:code/accept`; `POST /v1/auth/register` accepts `invitation_code`.
- `UserSerializer` gains `coach` (`null` or `{ id, coach_name, organization_name, engine_plans }`).
- Engine: `RegenerateWeeklyPlansJob` skips coached clients with `engine_plans: false`; `POST /training-plans/generate` and `/nutrition-plans/generate` → **409** `errors.coach_managed_plans` for them.
- Mobile (client): `src/api/coach.ts`; screen `(app)/coach.tsx` («Tu entrenador»: card + desvincularse with confirm; no coach → code input + pending invitations); deep link route `join/[code]` (logged in → preview + accept; logged out → register with code); Perfil row; onboarding & plan screen don't auto-generate/offer generate for coach-managed users.
- i18n es+en, API contract, DB schema, vision note, client manual chapter + screenshots.

### Out of scope
- Notifications and sending the invitation email (NUTRI-059). Coach panel UI (NUTRI-050). Applying coach plans (blocks tickets).

## Closed decisions
- The coach_client row **is** the client invitation (no reuse of member `invitations`): avoids leaking client invites into member flows. *(default)*
- Code: 8 chars from `ABCDEFGHJKLMNPQRSTUVWXYZ23456789`; link `nutriforma://join/<code>` (+ web `/join/<code>`). TTL 7 days (as members). Email invite = restricted to that email (case-insensitive); code-only = anyone holding the code. No email is sent. *(default)*
- Accept fails (422) if: not `invited`, expired, email mismatch, user is a member of that org, user already has an active coach.
- Not visible / other org → 404; member without permission → 403; coach-managed generate → 409.
- Archive an `invited` row = revoke the code. Unlink by client = archive. Reassign target must be an owner/coach member of the org; assistant target must be an `assistant` member.
- Coached client keeps solo-athlete flows otherwise (check-in, measurements) unchanged.

## Success criteria
- One request spec: invite → accept → appears in that coach's list, not in another coach's (same org) nor another org's.
- Matrix/policy specs for every role on each endpoint; RSpec, RuboCop, Brakeman, mobile typecheck/lint/Jest/export green.

## Architectural impact
- Services: backend, mobile. Decisions referenced: `permission-matrix-single-poro.md`, `pundit-scope-first-then-authorize.md`.

## Risks
- Regressing athlete plan generation: only users with an active link and `engine_plans=false` are affected; existing specs stay green.
