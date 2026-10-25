# Plan + tasks: NUTRI-016

## Strategy
Sustituir el formulario único por una máquina de pasos sobre el mismo estado.
El resultado se extrae a un componente propio porque se muestra tanto tras
enviar como al volver con el check-in ya hecho.

## Files to touch
- `mobile/src/app/(app)/checkin.tsx` — flujo por pasos y resultado.
- `mobile/src/features/checkin/format.ts` — `formatWeight`.
- `mobile/src/features/checkin/checkin-form.test.tsx` — reescrito.
- `mobile/src/i18n/es.ts` — claves `checkin.*`.

## New files
- Ninguno.

## Safety net
- Reversibility: PR revertible; el contrato no cambia.
- What can break: el envío (mismos campos), el aviso clínico (misma función),
  el resumen del check-in ya hecho.
- Rollback: `git revert`.

## Characterization tests (or verification)
- [x] 139 tests mobile, typecheck/lint en verde antes de empezar.

## Tasks (15–60 min)
- [x] 1. Claves i18n y `formatWeight`
- [x] 2. Máquina de pasos (peso, adherencia, entrenos, energía, hambre, sueño)
- [x] 3. Paso digestivo opcional con aviso clínico
- [x] 4. Envío único desde el último paso
- [x] 5. Pantalla de resultado (kcal antes → después, volumen, sin ajuste)
- [x] 6. Tests: recorrido, atrás, digestivo, resultado, resumen existente
- [x] 7. Verificación: jest, typecheck, lint
