# Plan + tasks: NUTRI-001

## Strategy
Añadir el módulo de perfil en `mobile/` (API + tipos), un wizard de onboarding
por pasos reutilizable para alta y edición, y la lógica de redirección "sin
perfil → onboarding". Reutilizar el cliente API, el tema y los componentes UI
existentes. Backend intacto.

## Files to touch
- `mobile/src/auth/context.tsx`: exponer si el usuario tiene perfil (para el gate).
- `mobile/src/app/index.tsx`: gate de entrada → onboarding si no hay perfil.
- `mobile/src/app/(app)/_layout.tsx`: redirigir a onboarding si falta perfil.
- `mobile/src/app/(app)/profile.tsx`: botón "Editar perfil" que abre el wizard en modo edición.
- `mobile/src/app/(app)/plan.tsx`: sin cambios de lógica (ya lee/genera plan); revisar landing tras onboarding.

## New files
- `mobile/src/api/profile.ts`: `getProfile()`, `createProfile()`, `updateProfile()` + tipo `Profile`.
- `mobile/src/constants/profile-options.ts`: enums (goal/sport/level/equipment) alineados con el contrato.
- `mobile/src/components/ui/option-group.tsx`: selector de opción única (chips) para los enums.
- `mobile/src/features/onboarding/wizard.tsx`: wizard por pasos con barra de progreso, estado y envío.
- `mobile/src/app/onboarding.tsx`: pantalla que monta el wizard (alta) y auto-genera plan al terminar.

## Safety net
- Reversibility: es funcionalidad nueva en la app; revertible quitando la ruta `onboarding` y el gate.
- What can break: la navegación de arranque (gate) podría dejar a un usuario con perfil atrapado si el check falla → el gate debe fallar "hacia las tabs", no hacia onboarding, ante error de red.
- Rollback plan: revertir el commit de la feature; el backend no cambia.

## Characterization tests (or verification)
Antes de tocar la navegación:
- [x] Verificar el flujo actual: registro → tabs (sin gate) sigue funcionando en Expo web.
- [x] Confirmar contra el backend real que `GET /v1/profiles/me` da 404 sin perfil y 200 con perfil.

## Tasks (15–60 min)
- [x] 1. `profile.ts`: tipo `Profile` + `getProfile()` (maneja 404→null), `createProfile()`, `updateProfile()` — mobile/src/api/profile.ts
- [x] 2. `profile-options.ts`: enums con etiqueta ES + value del contrato (goal/sport/level/equipment/sex) — mobile/src/constants/profile-options.ts
- [x] 3. `option-group.tsx`: componente de chips de selección única, estilo Nutriforma — mobile/src/components/ui/option-group.tsx
- [x] 4. `wizard.tsx`: wizard por pasos (físicos → objetivo/deporte/nivel → disponibilidad/material → nutrición opcional), barra de progreso, validación de obligatorios, callback `onSubmit(profileData)` — mobile/src/features/onboarding/wizard.tsx
- [x] 5. `onboarding.tsx`: monta el wizard en modo alta; al enviar → `createProfile` → auto-genera plan (`generateTrainingPlan` + `generateNutritionPlan`) → redirige a `/(app)/plan`; estados carga/error — mobile/src/app/onboarding.tsx
- [x] 6. Gate de entrada: al arrancar/login, cargar perfil; sin perfil → `/onboarding`, con perfil → `/(app)/plan`. Ante error de red → tabs (fail-open) — mobile/src/auth/context.tsx, mobile/src/app/index.tsx, mobile/src/app/(app)/_layout.tsx
- [x] 7. Edición desde Perfil: botón "Editar perfil" que abre el wizard precargado en modo edición → `updateProfile` (PUT) — mobile/src/app/(app)/profile.tsx (+ reutilizar wizard)
- [x] 8. Verificación end-to-end en Expo web contra el backend (flujo manual de la spec) + `tsc --noEmit` sin errores
