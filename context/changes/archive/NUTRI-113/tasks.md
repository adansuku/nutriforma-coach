# Plan + tasks: NUTRI-113

## Strategy
Foundation first (tokens, motion hook, haptics, primitives) by one agent, then three screen groups in parallel on disjoint files, then a test audit with the full gates, then docs (audit marks, design system, manual + screenshots). Each finding in `findings.md` is verified against the current code before changing it.

## Files to touch
- `mobile/src/constants/theme.ts` (+ test): `Motion`, `Pressed` tokens
- `mobile/src/components/ui/*`: button, chip, text-button, icon-button, screen-header, settings-section, check-button, card, reveal, option-group, field
- `mobile/src/app/(app)/_layout.tsx`: tab transition (fade, none under Reduce Motion)
- Screens: `(app)/plan.tsx`, `training/[id].tsx`, `nutrition/[id].tsx`, `exercise/[id].tsx`, `recipe/[id].tsx`, `checkin.tsx`, `progress.tsx`, `notices.tsx`, `notification-preferences.tsx`, `profile.tsx`, `injuries.tsx`, `meal-times.tsx`, `privacy.tsx`, `login.tsx`, features (`plan/substitution-sheet.tsx`, `nutrition/day-selector.tsx`, `progress/compliance.tsx`, `messages/messages-screen.tsx`, `onboarding/*`, `goal/goal-screen.tsx`, `legal/disclaimer-gate.tsx`)
- `mobile/src/i18n/es.ts`
- Docs: `docs/08-diseno/auditoria-app-2026-12.md`, `docs/08-diseno/sistema-visual.md`, `docs/manual/`, `tools/screenshots/screens.json`

## New files
- `mobile/src/hooks/use-motion.ts` (+ test), `mobile/src/lib/haptics.ts` (+ test)
- `mobile/src/components/ui/sheet.tsx`, `number-stepper.tsx`, `masked-field` helpers (+ tests)

## Safety net
- Reversibility: plain revert of the PR; no backend or data change.
- What can break: layout of buttons/chips (48 px), screen tests asserting old text.
- Rollback plan: revert the commit of the affected phase.

## Characterization tests (or verification)
- [x] Existing screen suites (`plan`, `progress`, `checkin`, `injuries`, primitives) pass before changes and are kept green.

## Tasks (15–60 min)
- [x] 1. Foundation: Motion/Pressed tokens, `useMotion`, `Reveal` on it, haptics wrapper + `expo-haptics`, tab transition — theme, hooks, lib, `(app)/_layout.tsx`
- [x] 2. Primitives: Button (minHeight, disabled ≠ pressed, focus ring), Chip 48 px, TextButton/IconButton targets, ScreenHeader title wraps, switch SettingRow (whole row, tokens, A50/C22), CheckButton ring contrast (B25), Card label (B6), OptionGroup selected icon + pressed (A10), `Sheet`, `NumberStepper` — `components/ui/*`
- [x] 3. Hoy and plan: B6, B11, B15/T3 Hoy feedback + streak celebration, B24, B27, B29, B30, B32 (Sheet), B37, B40, B44 — plan, training, nutrition, exercise, recipe, substitution sheet, day selector, compliance (StreakBlock)
- [x] 4. Tracking and access: C2, C3, C5, C13 (Sheet), C15, C20, A14, A17, A21, A24, A46, A49 — checkin, progress, compliance blocks, login/auth-shell, disclaimer gate, onboarding wizard, goal, meal-times
- [x] 5. Settings and messages: C22, A50, A52, C29, C30, C34, A35, A36, A38, A41, A42, A56 — notification-preferences, notices, messages, profile, edit-profile, injuries, privacy (meal-times A38 part goes with task 4)
- [x] 6. Test audit: every touched component has tests (Reduce Motion, ≥ 44 px, labels), Hoy feedback test; full mobile gates
- [x] 7. Docs: audit rows `✅ NUTRI-113`, `sistema-visual.md` §Movimiento + accesibilidad, manual + screenshots of touched screens
