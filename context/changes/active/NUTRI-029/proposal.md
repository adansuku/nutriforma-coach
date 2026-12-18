# NUTRI-029 — In-app notices (spec)

## Decisions (provisional where marked)
- Table `notices` (additive): user_id, kind, payload jsonb, dedupe_key (nullable, unique per user), read_at, timestamps.
- Texts live in the **client** (mobile i18n, `notices.<kind>.title/body`), the backend stores kind + payload only (keeps push NUTRI-038 able to reuse the same origin: `Notices::Create`).
- Kinds: `plan_generated` {week}, `checkin_processed` {adjustment_id|nil, rule, delta_kcal, delta_volume, notes}, `checkin_in_review` {checkin_id}, `checkin_reviewed` {status, comment, delta_kcal, delta_volume}, `plan_adjusted_injury`, `checkin_pending` {week}.
- Sources: ProcessCheckin (solo: checkin_processed; coached: checkin_in_review), Checkins::DecideReview (checkin_reviewed), RegenerateWeeklyPlansJob (plan_generated for reason checkin; plan_adjusted_injury for injury_changed), and checkin_pending created lazily on index when the current week has no check-in (dedupe_key `checkin_pending:<week>`; no scheduler needed). 🟡 provisional.
- Routes (V1, JWT, Pundit): GET /v1/notices -> {unread_count, notices[latest 50]}; PUT /v1/notices/:id/read; PUT /v1/notices/read_all. Notice JSON: id, kind, payload, read_at, created_at.
- Mobile: bell with unread badge in Hoy -> screen `notices` with large rows; tapping marks read and navigates (check-in, plan, progress).
- Out: marketing/achievements, push.
