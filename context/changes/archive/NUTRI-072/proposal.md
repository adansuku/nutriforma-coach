# NUTRI-072: App — textos fuera de i18n y fallos de maquetación

## Story
As an athlete, I want the app to read and lay out correctly on phone and desktop, so that nothing overlaps or looks broken.

## Goal
Every visible string of the app comes from `t()`; the five layout defects of the ticket are gone.

## Scope
### In scope
- Hardcoded strings: injuries, check-in clinical disclaimer, profile option labels (sex, goal, level, equipment, injury zones), tab labels, back button, substitution reasons, empty chart. Texts unchanged.
- Tab label «Check-in» on one line at 390 px (and narrower).
- Calorie text fits inside the ring (Hoy and meal day).
- Progress: «kg» sits with its number; chart does not clip first/last point.
- Injury zone chips look like buttons on their card.
- Desktop: app content has a maximum width, centred (sheets included).
- Manual screenshots regenerated.

### Out of scope
- Functional changes, navigation or redesign (NUTRI-110..113).

## Closed decisions
- Tab item: icon above label inside the pill (a row does not fit 4 × 97 px).
- Ring: consumed value large, «/ objetivo» small on a second line.
- Max width 560 px, one constant in `theme.ts`, applied at the root; no per-screen styles.
- Flat i18n keys in `es.ts`, as today.

## Success criteria
- No visible literal outside `t()` (brand name «Nutriforma» excepted).
- typecheck, lint, Jest, web export green; screenshots regenerated.

## Architectural impact
- Affected services: mobile. New decision: no.

## Risks
- Width wrapper could break full-height screens: check export screenshots on both viewports.
