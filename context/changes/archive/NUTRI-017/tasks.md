# Plan + tasks: NUTRI-017

## Strategy
Primero el cliente de objetivos, luego Progreso (datos + hoja de medida) y al
final Perfil. Las gráficas se mantienen; se envuelven con una descripción
textual en vez de reescribir el SVG.

## Files to touch
- `mobile/src/app/(app)/progress.tsx` — reescrito.
- `mobile/src/app/(app)/profile.tsx` — reescrito.
- `mobile/src/app/(app)/injuries.tsx` — cabecera del sistema visual.
- `mobile/src/i18n/es.ts` — claves `progress.*`, `profile.*`, `goal.event.*`.

## New files
- `mobile/src/api/goals.ts`
- `mobile/src/features/progress/labels.ts`
- tests de Progreso y Perfil.

## Safety net
- Reversibility: PR revertible; no cambia el contrato.
- What can break: registrar medida (mismo POST), enlaces del perfil, el test de
  i18n por el formato de claves.
- Rollback: `git revert`.

## Characterization tests (or verification)
- [x] 144 tests mobile, typecheck/lint en verde antes de empezar.

## Tasks (15–60 min)
- [x] 1. Cliente `goals` y etiquetas de prueba
- [x] 2. Cabecera, rangos y cifra de peso con variación
- [x] 3. Gráficas con descripción accesible
- [x] 4. Tarjeta de objetivo / invitación
- [x] 5. Hoja «Registrar medida»
- [x] 6. Perfil agrupado
- [x] 7. Tests de estados y navegación
- [x] 8. Verificación: jest, typecheck, lint
