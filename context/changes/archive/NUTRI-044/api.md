# NUTRI-044 — API contract (fixed before build)

Errors: `{ "error": "<i18n message>" }`. IDs uuid. Timestamps ISO 8601.

## CoachClient JSON (org side, `CoachClientSerializer.call`)
```json
{
  "id": "uuid", "organization_id": "uuid",
  "status": "invited|active|archived",
  "coach": { "id": "uuid", "name": "Ana", "email": "ana@x.com" },
  "client": { "id": "uuid", "name": "Luis", "email": "luis@x.com" } | null,
  "email": "luis@x.com" | null,          // invitation email (null for code-only)
  "code": "K7PX9QAM" | null,             // only while status == invited
  "invite_url": "nutriforma://join/K7PX9QAM" | null,
  "expires_at": "…" | null, "expired": false,
  "engine_plans": false,
  "assistant_ids": ["uuid"],
  "accepted_at": "…" | null, "archived_at": "…" | null, "created_at": "…"
}
```

## Organization side (`/v1/organizations/:organization_id/clients`)
| Method | Path | Body | Permission | Response |
|---|---|---|---|---|
| GET | `/clients?status=invited,active` (default invited+active; `archived` allowed) | – | view_clients (owner all / coach own / assistant assigned) | 200 `[CoachClient]` |
| POST | `/clients` | `{ "email"?: string, "coach_id"?: uuid (owner only) }` | invite_clients | 201 `CoachClient` |
| GET | `/clients/:id` | – | view_clients scope | 200 |
| PATCH | `/clients/:id` | `{ "coach_id"?: uuid }` (reassign_clients, owner) `{ "engine_plans"?: bool }` (assign_plans) | | 200 |
| POST | `/clients/:id/archive` | – | assign_plans | 200 |
| PUT | `/clients/:id/assistants/:user_id` | – | assign_plans | 200 `CoachClient` |
| DELETE | `/clients/:id/assistants/:user_id` | – | assign_plans | 200 `CoachClient` |

Not in scope for the user (non-member, other coach's client, other org) → 404. Member without permission → 403. Business rule violation → 422.

## Client side
- `GET /v1/coach` → 200
```json
{
  "coach": { "id": "<coach_client id>", "coach_name": "Ana", "organization_name": "Ana Training", "engine_plans": false, "since": "…" } | null,
  "pending_invitations": [ { "code": "K7PX9QAM", "coach_name": "Ana", "organization_name": "Ana Training", "expires_at": "…" } ]
}
```
  (`pending_invitations` = status invited, not expired, `email` == my email.)
- `DELETE /v1/coach` → 204 (archives the active link); 404 if no active coach.
- `GET /v1/client-invitations/:code` (public, case-insensitive code) → 200 `{ "coach_name", "organization_name", "email": string|null, "status": "invited|active|archived|expired", "expires_at" }`; 404 unknown code.
- `POST /v1/client-invitations/:code/accept` (auth) → 201 `{ "coach": <same object as GET /v1/coach .coach> }`; 422 if expired/not invited/email mismatch/member of org/already has coach.
- `POST /v1/auth/register` accepts `user.invitation_code` → registers (athlete) and accepts in one transaction; invalid code → 422, nothing created.

## User JSON (`/users/me`, `/auth/*`)
Adds `"coach": { "id", "coach_name", "organization_name", "engine_plans", "since" } | null`.

## Engine gate
User with an `active` coach link and `engine_plans == false`:
- `POST /v1/training-plans/generate`, `POST /v1/nutrition-plans/generate` → **409** `{ "error": I18n "errors.coach_managed_plans" }`.
- `RegenerateWeeklyPlansJob` does nothing for them.
