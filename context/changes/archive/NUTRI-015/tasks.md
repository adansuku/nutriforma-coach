# Plan + tasks: NUTRI-015

## Strategy
Primero los datos (tipos + getters por id), luego la hoja reutilizable y al
final las dos pantallas. La hoja se prueba a través de las pantallas porque su
único trabajo es pintar y emitir la elección.

## Files to touch
- `backend` — sin cambios.
- `mobile/src/api/plans.ts` — `getTrainingPlan`/`getNutritionPlan`, material y
  macros en los tipos.
- `mobile/src/api/recipes.ts` — `image_url` en la receta.
- `mobile/src/app/(app)/plan.tsx` — pasa `planId` + `sessionId`; tarjetas y
  anillo navegan a la comida.
- `mobile/src/features/plan/plan-screen.test.tsx` — nuevo destino del CTA.

## New files
- `mobile/src/features/plan/substitution-sheet.tsx`
- `mobile/src/features/plan/labels.ts` (intensidad, material, tags)
- `mobile/src/app/(app)/nutrition/[id].tsx`
- tests de detalle de entreno y de comida.

## Safety net
- Reversibility: pantallas nuevas; `training/[id]` sustituye un placeholder.
- What can break: el CTA de Hoy (params nuevos), la sustitución (debe seguir
  registrando el motivo), el typecheck por los tipos anidados.
- Rollback: `git revert` del PR.

## Characterization tests (or verification)
- [x] mobile 134 tests, typecheck/lint en verde antes de empezar.

## Tasks (15–60 min)
- [x] 1. Getters por id y tipos (material, macros, imagen de receta)
- [x] 2. Etiquetas de intensidad/material/tags
- [x] 3. Hoja de sustitución reutilizable
- [x] 4. Detalle de entreno (métricas, lista, cambio)
- [x] 5. Detalle de comida (anillo, barras, tarjetas, cambio)
- [x] 6. Navegación desde Hoy (sesión y comida)
- [x] 7. Tests de ambas pantallas + Hoy
- [x] 8. Verificación: jest, typecheck, lint
