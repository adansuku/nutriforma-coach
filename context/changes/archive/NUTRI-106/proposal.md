# NUTRI-106: App — edit the profile by sections and leave the initial form

## Story
As an athlete, I want to change one piece of my data without walking 13 steps, and to sign out
from the initial form, so that I never feel stuck.

## Context
QA 2026-12-17: edit profile reuses the wizard (13 steps); onboarding has no sign-out, "Siguiente"
greys out without saying why, and the sex question does not say why it is asked.

## Scope
### In scope
- `/edit-profile`: one scrollable screen, header + back, sections (personal data, goal, training,
  diet and allergies) prefilled; each saves on its own.
- Notice about the plan when a section has unsaved changes.
- Onboarding: discreet "Cerrar sesión" on every step, range message under numeric fields, sex help.
- Jest tests, client manual and screenshots.
### Out of scope
- New profile fields (NUTRI-041/042), sport list, profile API.

## Closed decisions
- Fields are editable in place (no "edit" tap): adding an allergy is Editar perfil → chip → Guardar (3 taps).
- "Guardar" and "Descartar" appear only in a section with changes; PUT sends only the changed fields.
- The sport grid is folded behind "Cambiar deporte" (current sport shown).
- An emptied body fat % is sent as `null` (clears it).
- Every field on this screen regenerates the week (`UpdateProfile`): the notice shows for any change;
  coach-managed accounts without engine plans get a "your coach will adjust it" wording instead.
- Range message shows as soon as a non-empty value is invalid; ranges are the current app ones.
- Leaving discards unsaved changes, no confirmation dialog; the screen reloads on each focus (tabs stay mounted).
- Load failure shows the header, a message and "Reintentar" (open note from NUTRI-105 review).

## Success criteria
- Allergy from Perfil in ≤ 3 taps, no unrelated questions.
- Back leaves without saving, to Perfil.
- Sign out available on every onboarding step.
- Out-of-range value shows the accepted values.
- Typecheck, lint, Jest, web export green; all texts via i18n (`es`).

## Architectural impact
- Affected services: mobile. No API or DB change. New decision: no.

## Risks
- Regenerating once per saved section: accepted, the job is idempotent on the active week.
