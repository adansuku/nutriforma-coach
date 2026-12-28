# NUTRI-060 — Coach ↔ client messages

1:1 conversation per coach link, with optional anchoring to a session or meal. Coach side in `/admin/panel` (Messages + client file), athlete side in the Expo app. Updates by polling.

## Design (decisions; 🟡 = provisional)
- **Tables (additive)**: `conversations(id uuid, coach_client_id unique FK, last_message_at)` — one per coach link (history stays with the link; archived link ⇒ read-only). `messages(id uuid, conversation_id, sender_id → users, body text ≤ 2000, image_url string null, session_id null, meal_id null, created_at)`; `message_reads` is avoided: `conversations.coach_read_at` / `client_read_at` timestamps (everything older than the stamp is read). Anchors reference the client's own session / meal (validated).
- **Image attachment** 🟡: no storage service exists (no Active Storage), so `image_url` accepts an `https` URL only; real uploads deferred until a storage service exists.
- **Permissions (Pundit)**: new `ConversationPolicy`/`MessagePolicy` on top of `ClientReach`: read = `view_client_data` reach (owner all, coach own, assistant assigned — read only); write = `assign_plans` reach (owner, own coach; assistant never writes). The client reads/writes only the conversation of their own active link. Out-of-reach ⇒ 404, no permission ⇒ 403.
- **API (v1)**: client: `GET /v1/conversation` (current link's conversation + unread count), `GET /v1/conversation/messages?after=<iso>&limit=`, `POST /v1/conversation/messages`, `PUT /v1/conversation/read`. Coach: same under `/v1/organizations/:org_id/clients/:id/conversation[...]`. Polling via `after` cursor; client suggests interval (`poll_interval_seconds` in response, 15 s 🟡). Action Cable = future improvement.
- **Anchors**: `GET /v1/conversation/messages` returns `session`/`meal` summary (id, date, title) per message so the app can link to the day. A coach comment on a session shows in the app linked to it (acceptance criterion).
- **Notifications**: `Notify` kind `message_new` (athlete: in-app + email per prefs; coach: in-app) with dedupe per conversation (one unread notice per conversation until read). Reuses NUTRI-059 catalog (kind already listed).
- **Panel**: «Mensajes» nav item (replaces the coming-soon page): list of conversations with unread badge, thread view with Turbo-frame polling (Stimulus controller, interval), composer; client file gets a «Mensajes» tab/link; calendar session/meal pages get a «Comentar» action that pre-fills the anchor.
- **App**: Messages screen (thread, composer, polling with AppState/focus awareness), anchored messages link to the plan day; unread badge on the entry point.
- i18n for every text (es default, en); API contract + schema + manual chapter + screenshots.

## Acceptance
A coach comment on a session appears in the client app linked to that session. Tests green (RSpec/Jest), gates green, docs updated.
