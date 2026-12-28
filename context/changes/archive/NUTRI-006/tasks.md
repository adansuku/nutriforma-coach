# Plan + tasks: NUTRI-006

## Strategy
De abajo arriba: primero completar la capa API (`injuries.ts`, con tests,
patrón `measurements.ts`), luego las constantes de zona (patrón
`profile-options.ts`), después la pantalla completa (carga → estado vacío /
lista → formulario de alta → eliminar), el enlace desde Perfil, y por último
el test de pantalla. `createInjury` ya existe de NUTRI-008, no se toca.

## Files to touch
- `mobile/src/api/injuries.ts`: añadir `listInjuries()`, `deleteInjury(id)`.
- `mobile/src/constants/profile-options.ts`: añadir `INJURY_AREAS: Option[]`
  (las 10 zonas de `Rules::InjuryZoneMap::ZONES`, label en español).
- `mobile/src/app/(app)/profile.tsx`: botón "Lesiones" → `/(app)/injuries`.
- `mobile/src/app/(app)/_layout.tsx`: registrar `<Tabs.Screen name="injuries"
  options={{ href: null }} />` (mismo patrón que `edit-profile`).

## New files
- `mobile/src/api/injuries.test.ts`: tests de `listInjuries`, `deleteInjury`
  (y cobertura de `createInjury` si no la tenía ya — verificar).
- `mobile/src/app/(app)/injuries.tsx`: pantalla completa.
- `mobile/src/features/injuries/injuries-screen.test.tsx` (o junto a la
  pantalla, a decidir en build): test de pantalla, patrón
  `progress-screen.test.tsx`.

## Safety net
- Reversibility: pantalla y ruta nuevas, aditivas — revertible con el commit;
  no toca backend ni pantallas existentes salvo un botón añadido en
  `profile.tsx` y una entrada en `_layout.tsx`.
- What can break: navegación de `(app)/_layout.tsx` si la entrada de rutas
  queda mal formada (patrón ya usado por `edit-profile`, bajo riesgo).
- Rollback plan: revertir el commit; no hay migración de datos ni cambio de
  contrato de API.

## Characterization tests (or verification)
No hay lógica de producto previa en pantallas nuevas que caracterizar.
`injuries.ts` ya tiene `createInjury` cubierto indirectamente por uso en
NUTRI-008 pero sin test propio — verificar si existe `injuries.test.ts` antes
de asumir que hay que crearlo desde cero.

## Tasks (15–60 min)
- [x] 1. `mobile/src/api/injuries.ts`: añadir `listInjuries()` (GET
      `/profiles/injuries` → `Injury[]`) y `deleteInjury(id)` (DELETE
      `/profiles/injuries/:id`, sin body, sin respuesta esperada — ver
      convención de `request<T>` para 204).
- [x] 2. `mobile/src/api/injuries.test.ts`: tests de `listInjuries`,
      `createInjury` (si no cubierto), `deleteInjury` — mockear
      `global.fetch`/`./storage`, patrón `measurements.test.ts`.
      → 3/3 pasan.
- [x] 3. `mobile/src/constants/profile-options.ts`: añadir
      `INJURY_AREAS: Option[]` con las 10 zonas (`rodilla`, `tobillo`,
      `cadera`, `isquiotibial`, `hombro`, `muneca`, `codo`, `lumbar`,
      `espalda`, `cuello`) — `value` en minúsculas sin tilde (coincide con
      las claves de `Rules::InjuryZoneMap::ZONES`), `label` en español con
      tilde donde corresponda para mostrar en UI.
- [x] 4. `mobile/src/app/(app)/injuries.tsx`: pantalla completa —
      - Carga: `listInjuries()` al montar; spinner mientras carga.
      - Lista: una fila por lesión (zona traducida vía `INJURY_AREAS` +
        nota si existe) con botón eliminar; sin lesiones → tarjeta de
        estado vacío con CTA a añadir la primera (patrón `progress.tsx`).
      - Formulario de alta: `OptionGroup` con `INJURY_AREAS` (zona
        obligatoria) + `Field` para nota opcional; botón "Añadir lesión"
        deshabilitado sin zona seleccionada.
      - Tras guardar o eliminar: refrescar lista desde el servidor
        (re-fetch `listInjuries()`, no mutación local) y mostrar aviso
        (texto, no modal) de que el cambio se aplicará en la siguiente
        generación de plan.
      - Error de red al listar/guardar/eliminar: mensaje genérico en
        español, no limpiar el formulario, no romper el resto de la
        pantalla.
      — mobile/src/app/(app)/injuries.tsx
- [x] 5. `mobile/src/app/(app)/profile.tsx`: añadir botón "Lesiones" que
      navega a `/(app)/injuries` (mismo patrón que "Editar perfil").
- [x] 6. `mobile/src/app/(app)/_layout.tsx`: registrar la ruta `injuries`
      como no-tab (`href: null`), igual que `edit-profile`.
- [x] 7. Verificar manualmente typecheck/lint tras la pantalla completa:
      `npm run typecheck` + `npm run lint` (recordar: si Metro/Expo está
      corriendo, reiniciar con `--clear` antes de verificar en
      navegador/dispositivo — no antes del typecheck, que no depende de
      Metro).
      → ambos limpios.
- [x] 8. `mobile/src/features/injuries/injuries-screen.test.tsx`: test de la
      pantalla completa con `@testing-library/react-native` — mockear
      `injuries.ts`; casos: (a) sin lesiones → estado vacío con CTA, (b) con
      lesiones → lista visible con zona traducida, (c) alta exitosa → la
      lista se refresca y aparece el aviso de aplicación en la siguiente
      generación, (d) eliminar → la lesión desaparece de la lista tras
      refetch, (e) error genérico al guardar/eliminar.
      → 5/5 pasan. "Añadir lesión" (título de tarjeta + botón) y el label de
      zona (chip + fila de lista) se solapan en texto — tests usan
      `getAllByText(...)[i]` para el elemento interactivo concreto.
- [x] 9. Verificación completa: `npm test` (suite completa) + `npm run
      typecheck` + `npm run lint` — confirmar verde; `npx expo export
      --platform web` para confirmar que el bundle compila con la
      pantalla nueva.
      → 60/60 tests, typecheck y lint limpios, bundle web compila incluyendo
      /injuries.

## Review fixes (round 1)

- [x] @nova-review-agent: `load()` sin try/catch dejaba el spinner infinito
      ante un fallo de red al listar, incumpliendo el caso "Failure" del
      proposal → mobile/src/app/(app)/injuries.tsx (nuevo estado `loadError`
      + pantalla de reintento; test `shows a retry option when the initial
      list fails to load`).
- [x] @nova-review-agent: sin guard de acciones concurrentes — eliminar una
      fila no deshabilitaba el resto de filas ni "Añadir lesión", incumpliendo
      el edge case explícito del proposal → mobile/src/app/(app)/injuries.tsx
      (flag derivado `busy = saving || deletingId !== null`, aplicado a todos
      los controles; test `disables adding while a deletion is in flight`).

Verificación tras los fixes: 62/62 tests, typecheck y lint limpios.
