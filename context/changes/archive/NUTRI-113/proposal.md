# NUTRI-113: App — microanimaciones, accesibilidad y feedback

## Story
As an athlete of any age, I want every control to be easy to hit, to be read out properly and to answer when I use it, so that the app feels clear and rewarding.

## Goal
Close the 45 findings tagged `113` in `docs/08-diseno/auditoria-app-2026-12.md` (list in `findings.md`), with one shared motion helper and the acceptance criteria of the ticket.

## Context
NUTRI-112 added the state/settings/confirm components; motion, touch targets, labels and feedback are still uneven (T1–T5, T7, A8, A9). Mobile only (`mobile/`), athlete app.

## Scope
### In scope
- All 45 findings of `findings.md` (A, B, C, T groups), each verified against current code first (some may be partly solved by NUTRI-112: note them, don't redo).
- Shared motion: `Motion` tokens + `useMotion` hook + `Pressed`/`Disabled` opacity tokens; haptics wrapper.
- New/changed primitives: `Sheet`, `NumberStepper`, `Chip` 48 px, `Button` `minHeight` + distinct disabled, `TextButton` 44 px target, switch row (whole row pressable, tokens), focus ring on web.
- Jest tests of every touched component (incl. no animation under Reduce Motion), screenshots + manual (`docs/manual/`), audit doc rows marked `✅ NUTRI-113`.
### Out of scope
- Navigation (111), visual style (112), push (038), backend changes, sport metrics (119), the 112 leftovers (C18, A40, B28, B43, B57).

## Closed decisions
- **Motion tokens** in `constants/theme.ts`: `Motion = { fast: 150, base: 220, slow: 250 }`, ease-out. `hooks/use-motion.ts` returns `{ reduceMotion, duration(token) }` (0 under Reduce Motion) and entering/exiting presets (fade, fade+slide-up 8 px, pop); `Reveal` uses it. Every animation goes through it. Under Reduce Motion: no animation at all (instant).
- **Press feedback**: one token `Pressed.opacity = 0.7`; disabled = `0.4` opacity + `accessibilityState.disabled` (A9: never equal to pressed). Applied in Button, Chip, TextButton, IconButton, ScreenHeader back, SettingRow, notices rows.
- **Haptics**: add `expo-haptics` (SDK 57, `npx expo install`). Wrapper `lib/haptics.ts` (`hapticSuccess`, `hapticLight`), no-op on web and swallowing errors; never required. Fired when marking done and on the day/streak celebration.
- **Sheet** (`components/ui/sheet.tsx`): `Modal animationType="none"`, overlay `c.overlay` fading in, panel sliding up with `Motion.base`; nothing animates under Reduce Motion; overlay is a button «Cerrar» (`accessibilityRole="button"`), panel `accessibilityViewIsModal`, capped at `AppMaxWidth`. Used by the measurement sheet (C13) and the substitution sheet (B32, T1, T5).
- **Hoy feedback (B15, T3, acceptance)**: Hoy has no check of its own (marking happens in the details). Hoy keeps the previous done ids of the day (ref across focus refetches); an item that turned done since last view pops its check in «Tu día», the ring/bar fill animates, and when the whole day becomes done an `InlineNotice` success «¡Día completado!» appears plus a streak celebration (pop of the streak count) and `hapticSuccess`. The notice shows also under Reduce Motion (text feedback, no motion).
- **Check-in weight (C2)**: `NumberStepper` — always an editable decimal field (comma or dot) with −/+ (0.1 kg) on the sides; the field never swaps for the stepper. Same component in the measurement sheet.
- **Dates/times (A46, A49)**: no native picker (no web support, new dep). Masked fields: date auto-inserts `/` (dd/mm/aaaa), time auto-inserts `:` (HH:MM), numeric keyboard; example text via i18n. Provisional (🟡).
- **C15**: compliance is always the last 8 weeks by backend design (`ProgressQuery`). The range chips only scope the charts: the compliance blocks move out of the ranged section with a heading that states «Últimas 8 semanas», and the text count matches the rows shown. No backend change.
- **Confirmations (B29, A35, A41, A38)**: use `ConfirmBlock` in place for «Desmarcar entreno» (if it has a rating), «Cerrar sesión» and «Eliminar» lesión. A38: no navigation guard (too invasive across back/tab routes); edit-profile and meal-times stop discarding dirty drafts on focus (only sections without changes reload) and show an info `InlineNotice` «Tienes cambios sin guardar» under the dirty section.
- **Save feedback (C29, A52, B37, A42)**: success/danger `InlineNotice` or short-lived toast-like notice near the control; errors announced (`accessibilityRole="alert"`).
- **Questions as headers (A24, A36, A21)**: `accessibilityRole="header"` on step questions and section titles; reading order puts the title first. Step transitions use `useMotion` fade+slide (onboarding, check-in, goal). Unify the «big question» to `Type.title` (112 note).
- **Web focus (T7)**: visible focus ring (`outline` 2 px `c.ink` via `:focus-visible` style on web) on Button, Chip, TextButton, Field, SettingRow; Enter sends in the message composer on web, Shift+Enter breaks line (C34).

## Expected behavior
- Normal: animations 150–250 ms; every control ≥ 44 px with role + label; done items give visible feedback in Hoy.
- Edge cases: Reduce Motion on → nothing animates, feedback still visible as text; large system text → no clipped button labels / header titles (wrap to 2 lines).
- Failure: save errors appear next to the control and are announced; «Marcar todo como leído» failing shows an error.

## Success criteria
- No animation runs with Reduce Motion (tests per animated component).
- All controls have an accessible label and measure ≥ 44 px (tests on primitives).
- Marking a session or meal as done gives visible feedback in Hoy (test).
- Typecheck, lint, Jest, web export green; texts via i18n (`es`).

## Architectural impact
- Affected services: mobile
- Referenced decisions: `light-only-theme-mvp1`
- Requires a new decision?: yes — shared motion helper + haptics wrapper (`context/decisions/`).

## Verification without automated tests
1. Run web export + screenshots (`tools/screenshots/run.sh`) for touched screens.
- No device here: Reduce Motion, haptics and large text on the phone are judged by code (noted in AUTOPILOT).

## Risks
- Broad change across ~30 files: split by area, gates after each phase.
- Parallel agents editing `i18n/es.ts`: each re-reads before editing, keys per namespace.
