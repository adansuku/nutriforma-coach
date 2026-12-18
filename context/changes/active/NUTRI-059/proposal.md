# NUTRI-059 — Coach notifications, email and preferences

Extends NUTRI-029 notices with the events and channels of `docs/11-plataforma-entrenador/vision.md §Notificaciones`.

## Design (decisions, provisional where marked)
- **Single emission point `Notify`** (`app/services/notify.rb`): `Notify.call(user:, kind:, payload:, dedupe_key:)`. Reads the user's preferences per kind and channel; in_app → `Notices::Create`; email → `NoticeMailer` (deliver_later); push → hook only (`Notify::PushChannel`, no-op/log until NUTRI-038).
- **Preferences**: additive table `notification_preferences(user_id, kind, channel, enabled)`; absent row = default (in_app on; email on for coach kinds + athlete `plan_assigned`/`coach_comment`/`message`; push off). API `GET/PUT /v1/notification_preferences`; panel screen in `/admin` settings; athlete screen in the app.
- **New kinds** — athlete: `plan_assigned`, `plan_updated`, `coach_comment` (existing `checkin_pending` stays). Coach: `checkin_received`, `session_completed`, `session_skipped`, `injury_reported`, `client_inactive`, `invitation_accepted`. `message_new` and `generation_done` (AI/image) are listed as kinds with no emitter yet (no messaging/AI generation feature exists) — 🟡 documented.
- Coach in-app notices: same `notices` table (coach is a User); `/admin` panel shows a list and unread bell. `GET /v1/notices` unchanged.
- **Email**: ActionMailer + i18n templates (es); `letter_opener` in dev; SMTP via ENV (`SMTP_ADDRESS`, `SMTP_USERNAME`, `SMTP_PASSWORD`…); without SMTP configured, delivery method `:logger`-style (log only).
- **Daily digest**: `CoachDailyDigestJob` (Sidekiq, recurring daily 08:00) sends one email to each coach with the last 24h of unread coach notices, if email digest preference is on (`kind: daily_digest`, channel email).
- `client_inactive`: produced by `ClientInactivityJob` (daily; no completion/check-in in 5 days for an active client), dedupe per client per day-bucket.
- Push: hook only.

## Acceptance
Submitting a check-in creates an in-app notice and an email (logged) for the coach (when coached and prefs allow). Tests green; API contract + schema + i18n; manual chapter.
