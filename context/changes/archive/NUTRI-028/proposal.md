# NUTRI-028 — Objetivo con fecha en la app (spec)

Classification: feature. Services: backend (small serializer addition), mobile.

## Decisions (provisional, see AUTOPILOT.md)
- Starting point = `starting_level` reusing the profile LEVEL options (NUTRI-013 left "current time vs target" open; Runna-style time is NOT adopted).
- Event types offered: `5k`, `10k`, `half_marathon`, `marathon` (the catalogued ones); `target_metric` is not asked.
- Only one goal is shown/edited (the soonest active one); the app creates one at a time.
- Viability warning: `viability.message` shown verbatim; the only "alternative" the backend can offer is moving the date, so the warning card has a "Cambiar la fecha" action. Warning never blocks saving.
- Backend addition (additive): `current_phase` in the goal payload: `{ phase_type, starts_on, ends_on } | null` (phase containing today; null before the first phase starts or after the last).

## API contract change
`goal` gains `"current_phase": { "phase_type": "base|build|peak|taper", "starts_on", "ends_on" } | null`.

## App
- `/(app)/goal` screen: stepwise form (one question per screen, onboarding style): event type -> date -> starting level -> confirm. Create (POST) or edit (PATCH) the existing goal; delete (DELETE) with confirmation. After save, shows viability warning if any.
- Progress: goal card shows date, weeks left, current phase label, warning; taps lead to the goal screen. Empty state has a "Crear objetivo" button.
- Profile: row "Objetivo con fecha" -> goal screen.
- All text via i18n (`mobile/src/i18n/es.ts`).

## Acceptance
- Create a goal with date -> visible in Progress with weeks left and phase.
- Short deadline -> warning shown, never silent.
