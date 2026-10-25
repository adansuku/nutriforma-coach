# Plan + tasks: NUTRI-014

## Strategy
Primero el contrato (campo aditivo `image_url`), luego i18n y los helpers puros
(día real, comidas, check-in) con tests, y al final la pantalla. Los helpers se
prueban sin render, así el cálculo del día real queda fijado antes de la UI.

## Files to touch
- `backend/app/serializers/recipe_serializer.rb` — `image_url` en la lista.
- `mobile/src/api/plans.ts` — tipos de receta/ejercicio con `image_url` y kcal.
- `mobile/src/app/(app)/plan.tsx` — pantalla Hoy.
- `mobile/src/features/plan/plan-screen.test.tsx` — tests de la pantalla.
- `mobile/src/app/(app)/training/[id].tsx` — destino mínimo del CTA.

## New files
- `mobile/src/i18n/{index,es}.ts` + test.
- `mobile/src/features/hoy/hoy.ts` + test (día real, comidas, check-in, labels).

## Safety net
- Reversibility: quitar i18n/helpers es borrar ficheros; el campo del serializer
  es aditivo.
- What can break: los tests de sustitución de la pantalla (se eliminan junto con
  la UI, que pasa a 015); el contrato de `/v1/recipes` (campo extra).
- Rollback: `git revert` del PR.

## Characterization tests (or verification)
- [x] `npx jest --ci` en verde antes de tocar (24 suites / 110 tests).
- [x] backend 268 ejemplos en verde.

## Tasks (15–60 min)
- [x] 1. `image_url` en `RecipeSerializer::LIST_FIELDS` + tipos mobile
- [x] 2. Diccionario i18n `es` + `t()` + test
- [x] 3. Helpers `hoy.ts` (día real, comidas, check-in, etiquetas) + test
- [x] 4. Pantalla Hoy con las primitivas
- [x] 5. Ruta mínima `training/[id]`
- [x] 6. Tests de pantalla (plan, vacío, descanso, check-in)
- [x] 7. Verificación: jest, typecheck, lint, rspec
