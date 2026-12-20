# Plan + tasks: NUTRI-111

## Strategy
Cabecera común con zona segura primero (orquestador), luego dos frentes en paralelo con ficheros disjuntos: (A) shell, Perfil, avisos, acceso; (B) Hoy, entreno, comidas, check-in. Al final tests, gates, capturas y manual.

## Files to touch
- A: `components/ui/tab-bar.tsx`, `app/(app)/_layout.tsx`, `profile.tsx`, `injuries.tsx`, `goal`/`meal-times`/`legal`/`privacy`/`notices`/`notification-preferences`/`progress.tsx`, `features/{coach,goal,messages,onboarding,notices,meal-times}`, `login.tsx`, `reset-password.tsx`, `features/notices/notices.ts`.
- B: `app/(app)/plan.tsx`, `training/[id].tsx`, `nutrition/[id].tsx`, `exercise/[id].tsx`, `recipe/[id].tsx`, `checkin.tsx`, `features/hoy`, `features/plan`.
- Ambos: `i18n/es.ts` (cada uno en su namespace).

## Safety net
- Reversibility: solo `mobile/`, sin backend ni migraciones; revertir el PR.
- What can break: navegación atrás (cubierto por `back-navigation.test.tsx`), tests de pantallas que buscan textos.

## Characterization tests
- [x] `back-navigation.test.tsx` y `tab-bar.test.tsx` existentes en verde antes de tocar.

## Tasks
- [x] 1. `ScreenHeader`: zona segura, `showBack`, margen propio — `components/ui/screen-header.tsx` (+test)
- [ ] 2. A: pestaña padre + detalles declarados — `tab-bar.tsx`, `(app)/_layout.tsx` (+tests)
- [ ] 3. A: cabecera fuera del scroll y en carga/error en secundarias de Perfil, Avisos, Mensajes, Progreso, Perfil — A2, T8, A3, C23, A7, C19
- [ ] 4. A: Perfil por secciones, Mensajes en Perfil, «Escribir a tu entrenador», fallbacks, `coach_comment`, Avisos C26 (+tests)
- [ ] 5. A: Acceso «atrás» y Nueva contraseña «Volver a iniciar sesión» — A15, A20 (+tests)
- [ ] 6. B: Hoy — zona segura, B5, B7, B10, B54 (+tests)
- [ ] 7. B: Entreno — B18, B21, selector de sesiones B54; Comidas B42; Ejercicio/Receta con cabecera nueva (+tests)
- [ ] 8. B: Check-in — C7 sin flecha, C6, C8 (+tests)
- [ ] 9. Tests de navegación: atrás en todas las secundarias, pestaña marcada, contadores de Hoy — test-engineer + gates
- [ ] 10. Capturas (`screens.json`, `run.sh`) y capítulo del manual del cliente; marcar hallazgos resueltos en la auditoría — docs-writer
