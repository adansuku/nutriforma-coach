# NUTRI-105 — App: back navigation, keyboard submit, web title/lang

Type: quick-fix bundle (`fix/`). Services: mobile (athlete app), backend (one additive field).

## Scope and closed decisions
1. Back from hidden tab screens returns to the previous screen: `backBehavior="history"` on `(app)/_layout.tsx`
   (covers the header arrow and Android back/gesture). Secondary screens opened directly (web reload,
   no history) fall back to Perfil.
2. Login/register: email (and name) use `returnKeyType="next"` and focus the next field; password uses
   `returnKeyType="go"` and submits. No double submit while a request is in flight.
3. Password placeholder "••••••••" is removed.
4. Web: `<html lang="es">` (`src/app/+html.tsx`) and a title per screen, "<Screen> · Nutriforma", in i18n.
5. Check-in answers agree with their question, moved to i18n. Meal plan adherence:
   Nada / Poco / A medias / Casi todo / Del todo (provisional). Sleep: Muy mal / Mal / Normal / Bien / Muy bien (provisional).
   Numeric values sent to the API do not change.
6. Own invitation code: `GET /v1/client-invitations/:code` stays public; when a valid JWT is sent it adds
   `viewer_relation`: `"own"` (the viewer is the inviting coach), `"member"` (another member of the
   inviting organization) or `null`. Also `null` without a token. The app sends the token if it has one,
   and for `own`/`member` shows a clear message and no accept button. Applies to the join screen and the
   code form in «Tu entrenador». Accept already rejects members with 422 (keep, cover with request spec).

## Out of scope
NUTRI-072 layout bugs, NUTRI-033, NUTRI-106 (profile editing sections).

## Acceptance criteria
- From Perfil → Tu entrenador / Editar perfil / Lesiones / Horario de comidas, back returns to Perfil.
- Enter in the password field signs in or creates the account.
- Browser tab title contains «Nutriforma» and the document declares `lang="es"` (also in the static export).
- Own invitation code: clear message, no accept button; API rejects acceptance.
- Typecheck, lint, Jest, web export, RSpec, RuboCop, Brakeman green; texts via i18n (`es`).
