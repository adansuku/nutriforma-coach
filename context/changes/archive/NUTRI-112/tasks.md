# Plan + tasks: NUTRI-112

## Strategy
Base primero (tokens, cliente API, componentes y `useResource`), luego cinco frentes de pantallas en paralelo con ficheros disjuntos, después auditoría de tests y gates, y al final capturas, manual y docs de diseño.

## Files to touch
- Base: `constants/theme.ts`, `api/client.ts`, `components/ui/*` (nuevos + `button.tsx`, `field.tsx`, `chip.tsx`), `hooks/use-resource.ts`, `i18n/es.ts` (`common.*`, `ui.*`).
- A Hoy: `app/(app)/plan.tsx`, `features/hoy/*`, `features/plan/messages-button.tsx`, `notice-bell.tsx`, `photo-card.tsx`.
- B Entreno: `training/[id].tsx`, `exercise/[id].tsx`, `features/plan/{session-feedback,substitution-sheet,steps-list,coach-tag}.tsx`.
- C Comidas: `nutrition/[id].tsx`, `recipe/[id].tsx`, `features/nutrition/*`.
- D Seguimiento: `checkin.tsx`, `features/checkin/*`, `progress.tsx`, `features/progress/*`.
- E Ajustes y social: `notices.tsx`, `notification-preferences.tsx`, `features/messages/*`, `features/notices/*`, `profile.tsx`, `features/onboarding/edit-profile-screen.tsx`, `features/goal/*`, `privacy.tsx`, `features/coach/*` (menos `join-screen`), `injuries.tsx`, `meal-times.tsx`, `legal.tsx`.
- F Acceso: `welcome.tsx`, `login.tsx`, `forgot-password.tsx`, `reset-password.tsx`, `onboarding.tsx`, `+not-found.tsx`, `features/auth/*`, `features/legal/*`, `features/onboarding/wizard.tsx`, `features/coach/join-screen.tsx`, `features/coach-web/*`.

## Safety net
- Reversibility: solo `mobile/` y docs; revertir el PR.
- What can break: tests que buscan textos; `no-literals.test.ts`.

## Characterization tests
- [x] Jest en verde antes de tocar (línea base).

## Tasks
- [x] 1. Base: tokens, cliente con timeout y error tipado, componentes nuevos, `useResource`, `Button danger` (+tests)
- [x] 2. A Hoy: B1, B2, B3, B4, B8, B9, B12, B14, B52 (Hoy), B53 (+tests)
- [x] 3. B Entreno/Ejercicio: B16, B19, B20, B22, B23, B26, B31, B33, B34, B35, B36, B49–B52 (+tests)
- [x] 4. C Comidas/Receta: B38, B39, B41, B45, B46, B47 (+tests)
- [x] 5. D Check-in/Progreso: C1, C4, C9–C12, C14, C16–C18, C21, B13 (+tests)
- [x] 6. E Ajustes y social: C27, C28, C31, C32, C33, A33, A34, A37, A39, A11, A43, A44, A45, B48, A47, A48, A53, A54, A55, A57, A58, A60, lesiones de 118, fechas con idioma (+tests)
- [x] 7. F Acceso: A12, A13, A16, A18, A19, A23, A25, A26, A27, A28, A29, A30, A31, T8 (bienvenida, panel web) (+tests)
- [x] 8. Auditoría de tests y gates — test-engineer
- [x] 9. Capturas, manual del cliente, `docs/08-diseno/` y auditoría marcada — docs-writer
