# Plan + tasks: NUTRI-018

## Strategy
Primero el wizard (más riesgo), luego la bienvenida y el gate, y al final el
login. El wizard mantiene el componente compartido con «Editar perfil».

## Files to touch
- `mobile/src/features/onboarding/wizard.tsx` — reescrito por pasos.
- `mobile/src/app/login.tsx` — modo por parámetro, i18n, aviso médico.
- `mobile/src/app/index.tsx` y `_layout.tsx` — ruta de bienvenida.
- `mobile/src/components/ui/option-group.tsx` — `hideLabel`.
- `mobile/src/i18n/es.ts` — `welcome.*`, `login.*`, `onboarding.*`.

## New files
- `mobile/src/app/welcome.tsx`
- `mobile/src/features/onboarding/wizard.test.tsx`

## Safety net
- Reversibility: PR revertible; `POST /profiles` no cambia.
- What can break: editar perfil (mismo wizard), gate de entrada, login.
- Rollback: `git revert`.

## Characterization tests (or verification)
- [x] 147 tests mobile, typecheck/lint en verde antes de empezar.

## Tasks (15–60 min)
- [x] 1. Wizard de 13 pasos con `StepBar` y validación
- [x] 2. Tests: bloqueo, atrás, rango, envío
- [x] 3. Bienvenida con beneficios y acciones
- [x] 4. Gate y layout
- [x] 5. Login: modo, i18n y aviso médico
- [x] 6. Verificación: jest, typecheck, lint
