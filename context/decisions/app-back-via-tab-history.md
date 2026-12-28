# App «back»: tab history instead of a stack for the secondary screens

**Date**: 2026-12-17

## Context
The athlete app's secondary screens (profile sub-screens, training and meal
detail) are hidden tab routes. The tab navigator's default back goes to the
first tab, so «back» from Perfil → Tu entrenador landed on Hoy (NUTRI-105).

## Decision
`backBehavior="history"` on the tabs, plus `useGoBack(fallback)` for screens
opened without history (web reload, deep link).

## Alternatives considered
- **Move secondary screens into a stack**: textbook navigation and native
  transitions, but moves routes, changes URLs handling and the custom tab bar.

## Consequences
- Back between visible tabs also returns to the previous tab, not to Hoy.
- Hidden screens stay mounted as tabs (NUTRI-106 may revisit this).
- On web, after a reload the fallback can leave a duplicate history entry.
