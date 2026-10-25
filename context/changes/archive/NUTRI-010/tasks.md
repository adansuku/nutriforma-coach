# Plan + tasks: NUTRI-010

## Strategy
Primero tokens y fuentes (la base que todo lo demás consume), después los
componentes de abajo arriba (átomos → compuestos), luego la tab bar, y al final
la migración mecánica de las pantallas existentes con los tests como red.

## Files to touch
- `mobile/package.json` — dependencias de fuentes.
- `mobile/app.json` — `userInterfaceStyle: "light"`.
- `mobile/src/constants/theme.ts` — tokens nuevos + escalas.
- `mobile/src/app/_layout.tsx` — carga de fuentes.
- `mobile/src/app/(app)/_layout.tsx` — tab bar propia.
- `mobile/src/components/ui/*.tsx` — componentes nuevos y reescritos.
- `mobile/src/app/(app)/*.tsx`, `src/app/{login,onboarding,index}.tsx`,
  `src/features/**` — migración de tokens y tamaños.
- `mobile/src/components/themed-text.tsx`, `themed-view.tsx`, `src/hooks/*`.

## New files
- `src/components/ui/{card,photo-card,chip,progress-ring,progress-bar,step-bar,scale-option,screen-header,tab-bar}.tsx`
- `src/constants/theme.test.ts` y `src/components/ui/*.test.tsx`

## Safety net
- Reversibility: rama única `refactor/NUTRI-010-*`; revert = `git revert` del PR.
- What can break: renders de pantallas existentes (colores/tamaños) y tests de
  `plan`, `progress`, `injuries`, `checkin`.
- Rollback plan: los tests de pantalla existentes corren en cada paso; si una
  pantalla se rompe, se arregla antes de seguir.

## Characterization tests (or verification)
Antes de modificar código existente:
- [x] Baseline: `npm test`, `npm run typecheck` y `npm run lint` en verde.
- [x] Tests de pantalla existentes (`plan`, `progress`, `injuries`) como red.

## Tasks (15–60 min)
- [x] 1. Instalar `@expo-google-fonts/barlow` + `barlow-condensed` y fijar tema claro — `package.json`, `app.json`
- [x] 2. Reescribir `theme.ts` con los tokens del doc y las escalas — `constants/theme.ts`
- [x] 3. Test que fija los valores de token del doc — `constants/theme.test.ts`
- [x] 4. Cargar las 5 variantes de fuente al arrancar — `app/_layout.tsx`
- [x] 5. `Button` con 3 variantes (56 px, píldora) + test — `components/ui/button.tsx`
- [x] 6. `Card`, `Chip` + tests — `components/ui/{card,chip}.tsx`
- [x] 7. `PhotoCard` (imagen + chip + velo) + test — `components/ui/photo-card.tsx`
- [x] 8. `ProgressRing`, `ProgressBar` + tests — `components/ui/{progress-ring,progress-bar}.tsx`
- [x] 9. `StepBar`, `ScaleOption` (texto + barras) + tests — `components/ui/{step-bar,scale-option}.tsx`
- [x] 10. `ScreenHeader` (atrás + título) + test — `components/ui/screen-header.tsx`
- [x] 11. Rehacer `Field` y `OptionGroup` sobre tokens — `components/ui/{field,option-group}.tsx`
- [x] 12. Tab bar propia (icono + etiqueta + píldora, 4 pestañas) + test — `components/ui/tab-bar.tsx`
- [x] 13. Conectar la tab bar y "Hoy" — `app/(app)/_layout.tsx`
- [x] 14. Migrar colores/tamaños en pantallas y features — `src/app/**`, `src/features/**`
- [x] 15. Migrar `themed-text`/`themed-view` y hooks al sistema nuevo — `src/components/*`, `src/hooks/*`
- [x] 16. Verificación final: typecheck, lint, jest, y barrido de hex/fontSize sueltos
