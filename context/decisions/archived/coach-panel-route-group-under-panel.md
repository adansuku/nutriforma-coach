# Coach panel: role-based route group in the same Expo app, under `/panel`

**Date**: 2026-12-17 (NUTRI-050)

## Decision
The coach panel lives in the Expo app as the route group `(coach)`, with every
screen under `(coach)/panel/` (URLs `/panel`, `/panel/clients`, …). The entry
gate routes by account type: `user.role === 'coach'` → `/panel` (no profile or
onboarding check); athletes keep the current flow. `(app)/_layout` sends coaches
to the panel and `(coach)/_layout` sends athletes to `/plan`. The current
organization is the first of `user.memberships` (no switcher yet).

## Discarded alternatives
- Screens at the root of `(coach)` (`(coach)/index.tsx`): expo-router resolves
  it to `/`, clashing with the entry gate (`src/app/index.tsx`) — "conflicting
  screens with the same pattern".
- A second frontend (Rails/Hotwire) for coaches: rejected in the vision
  (duplicates the design system and the API contract).

## Why
`/panel` keeps coach URLs apart from athlete ones (`/coach` is the athlete's
«Tu entrenador»; `/settings`, `/messages` could clash later) and reuses the
typed API client, auth and design system.

## Accepted cost
Coach URLs carry a `/panel` prefix. A user who is both a coach and someone's
client sees only the panel (the account type decides); revisit if that case
becomes real.
