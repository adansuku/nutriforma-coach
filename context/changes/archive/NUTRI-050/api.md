# NUTRI-050 — API contract (fixed before build)

Both endpoints are read-only, authenticated (JWT), under `/v1`. Rules of §9/§10 of
`docs/03-api/contrato-api.md`: not a member → 404; client out of reach → 404.
`coach_client_id` is the id of the link row (`coach_clients`), i.e. the `{id}` of
`/organizations/{org}/clients/{id}`. `client_name` = the client's name, else their
email, else the invitation email, else null.

## GET /organizations/{organization_id}/dashboard

Reach = `view_clients` (owner all, coach own, assistant assigned). Only links in reach.

```
200: {
  "organization_id": "uuid",
  "counts": { "active_clients": 3, "invited_clients": 1 },
  "pending_checkins": [            // check-ins of ACTIVE clients dated in the last 7 days (today-6..today), newest first, max 20
    { "coach_client_id", "client_name", "checkin_id", "date", "week", "adherence", "energy" } ],
  "skipped_sessions": [            // sessions of ACTIVE clients dated today-7..today-1, not completed, newest first, max 20
    { "coach_client_id", "client_name", "session_id", "date", "name": "..." | null, "type": "..." } ],
  "alerts": [                      // newest first, max 20
    { "kind": "no_checkin" | "injury" | "invitation_expired",
      "coach_client_id", "client_name", "date", "detail": "..." | null } ]
}
404: not a member
```
Alerts (provisional defaults):
- `no_checkin`: active client accepted ≥ 14 days ago with no check-in dated in the last 14 days. `date` = last check-in date or `accepted_at` date; `detail` = null.
- `injury`: injury of an active client created in the last 7 days. `date` = created date; `detail` = injury `area` key.
- `invitation_expired`: link `invited` with `expires_at` in the past. `date` = expires_at date; `detail` = invitation email or null.
"Today" uses the request time zone (`X-Time-Zone`, as the plan calendar does) when available.

## GET /organizations/{organization_id}/clients/{id}/overview

Scope first with `view_clients` (out of reach → 404), then authorize `view_client_data`
(owner all, coach own, assistant `read_only` = assigned clients; all can read).
Any status (invited, active, archived).

```
200: {
  "client":   { ...client JSON (§10.1, CoachClientSerializer) },
  "profile":  { ...same as GET /profiles/me } | null,     // null while invited or without profile
  "goals":    [ { ...same as GET /profiles/goals } ],     // active goals only
  "injuries": [ { ...same as GET /profiles/injuries } ],
  "checkins": [ { ...same as GET /checkins item } ],       // last 8, newest first
  "progress": { ...same as GET /progress } ,              // last 12 weeks; empty series when no client
  "plans": {
    "training":  { "id", "origin", "starts_on", "ends_on" } | null,                 // plan covering today, else most recent
    "nutrition": { "id", "origin", "starts_on", "ends_on", "target_kcal" } | null }
}
404: not a member, or client out of reach
```
