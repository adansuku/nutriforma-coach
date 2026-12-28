# Plan + tasks: NUTRI-067

## Strategy
Cambio solo en mobile. Nuevo componente de chips multiselección, constantes de valores cerrados con etiquetas i18n, y el wizard pasa a manejar `string[]` en dieta/alergias. Pantallas contenedoras muestran el 422 del backend; Plan avisa de `unfilled_meals`.

## Files to touch
- `mobile/src/constants/profile-options.ts`: `DIET_PREFS`, `ALLERGIES` (valor + clave i18n).
- `mobile/src/i18n/es.ts`: etiquetas, aviso de `unfilled_meals`, textos de editar perfil.
- `mobile/src/api/profile.ts`: `ProfileInput.diet_prefs/allergies?: string[]`.
- `mobile/src/api/plans.ts`: `NutritionPlan.unfilled_meals?`.
- `mobile/src/features/onboarding/wizard.tsx`: pasos multi, Draft con arrays, submit con arrays.
- `mobile/src/app/onboarding.tsx`, `mobile/src/app/(app)/edit-profile.tsx`: 422 visible, precarga filtrada, i18n.
- `mobile/src/app/(app)/plan.tsx`: aviso `unfilled_meals`.

## New files
- `mobile/src/components/ui/multi-option-group.tsx` (+ test).

## Safety net
- Reversibility: revert del PR (sin cambios de backend ni BD).
- What can break: el wizard (13 pasos) y la precarga de editar perfil.
- Rollback plan: `git revert` del merge.

## Characterization tests (or verification)
- [x] `wizard.test.tsx` existente cubre el flujo y el submit (se actualiza el payload esperado con arrays).

## Tasks (15–60 min)
- [x] 1. Constantes + i18n + tipos de API — `profile-options.ts`, `es.ts`, `api/profile.ts`, `api/plans.ts`
- [x] 2. `MultiOptionGroup` con test — `components/ui/multi-option-group.tsx`
- [x] 3. Wizard con pasos multiselección y envío como array, tests — `wizard.tsx`, `wizard.test.tsx`
- [x] 4. Onboarding y editar perfil: 422 del backend, precarga filtrada, i18n, tests — `onboarding.tsx`, `edit-profile.tsx`
- [x] 5. Aviso de `unfilled_meals` en Plan, test — `plan.tsx`
- [x] 6. Gates mobile (typecheck, lint, test:ci, export web)
- [x] 7. Docs: contrato/manual (capturas de onboarding/editar perfil si aplica)
