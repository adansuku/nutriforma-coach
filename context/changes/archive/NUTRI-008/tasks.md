# Plan + tasks: NUTRI-008

## Strategy
Construir de abajo arriba: primero la capa API (`checkins.ts`, con tests, siguiendo
el patrón exacto de `profile.ts`/`plans.ts`), luego los datos estáticos (etiquetas
provisionales de escalas), luego la pantalla (formulario → envío → resultado),
reusando `OptionGroup`/`Field`/`Button` ya existentes. El flujo de injuries
("molestia nueva") reusa `POST /profiles/injuries` sin tocar el payload del checkin.

## Files to touch
- `mobile/src/app/(app)/checkin.tsx`: reemplazar el stub por el flujo real
  (prepare → formulario → submit → resultado / ya-completado).

## New files
- `mobile/src/api/checkins.ts`: tipos `Checkin`, `CheckinPrepare`, `Adjustment`,
  `CheckinInput` + `prepareCheckin()`, `createCheckin()`, `listCheckins()`,
  `listAdjustments()`.
- `mobile/src/api/checkins.test.ts`: tests de la capa API (mocks de fetch, mismo
  patrón que `client.test.ts`).
- `mobile/src/api/injuries.ts`: `createInjury(input)` — wrapper mínimo sobre
  `POST /profiles/injuries` (no existe aún en mobile, confirmado en la investigación).
- `mobile/src/features/checkin/scale-labels.ts`: diccionario de etiquetas
  provisionales por escala (energy/hunger/sleep/adherence/digest_bloating/
  digest_transit), comentado como pendiente de validación del socio experto.
- `mobile/src/features/checkin/format.ts`: helpers de formato — porcentaje con
  signo para `delta_kcal`/`delta_volume`.
- `mobile/src/features/checkin/checkin-form.test.tsx` (o similar): test de la
  lógica de estado (ya-completado vs formulario; envío exitoso muestra resultado).

## Safety net
- Reversibility: pantalla nueva reemplaza un stub sin lógica — revertible con el commit;
  no toca backend ni otras pantallas.
- What can break: nada existente — `checkin.tsx` no tenía lógica previa que romper.
- Rollback plan: revertir el commit; el stub anterior no tenía comportamiento que preservar.

## Characterization tests (or verification)
No hay lógica de producto previa en `checkin.tsx` que caracterizar (era un stub
estático). No aplica.

## Tasks (15–60 min)
- [x] 1. `mobile/src/api/checkins.ts`: tipos `Checkin` (todos los campos del
      `CheckinSerializer::FIELDS`), `CheckinPrepare` (`week, weight, workouts_done,
      workouts_planned`), `Adjustment` (`id, checkin_id, date, delta_kcal,
      delta_volume, notes, rule`), `CheckinInput` (campos permitidos en
      `checkin_params`, sin `extras` salvo que se necesite). Funciones:
      `prepareCheckin()` GET `/checkins/prepare`, `createCheckin(input)` POST
      `/checkins` body `{ checkin: input }` devolviendo `{ checkin, adjustment }`,
      `listCheckins()` GET `/checkins`, `listAdjustments()` GET `/adjustments` —
      mobile/src/api/checkins.ts
- [x] 2. `mobile/src/api/checkins.test.ts`: tests mockeando `global.fetch` y
      `./storage` (mismo patrón que `client.test.ts`) — cubrir `prepareCheckin`,
      `createCheckin` (verificar el wrapper `{ checkin: ... }` en el body y que
      devuelve `{ checkin, adjustment }`, incluido el caso `adjustment: null`),
      `listCheckins`, `listAdjustments` — mobile/src/api/checkins.test.ts
      → 5/5 pasan.
- [x] 3. `mobile/src/api/injuries.ts`: tipo `Injury` (`id, profile_id, area, note`),
      `InjuryInput` (`area, note?`), función `createInjury(input)` POST
      `/profiles/injuries` body `{ injury: input }` — mobile/src/api/injuries.ts
- [x] 4. `mobile/src/features/checkin/scale-labels.ts`: diccionario
      `SCALE_LABELS` con 5 entradas por escala (energy, hunger, sleep, adherence)
      y las de digest (digest_bloating 0-3, digest_transit 1-7 con las
      descripciones Bristol simplificadas) — comentario de cabecera explícito:
      "PROVISIONAL — pendiente de validación del socio experto (motor-reglas.md
      §5.5)" — mobile/src/features/checkin/scale-labels.ts
- [x] 5. `mobile/src/features/checkin/format.ts`: `formatPercent(value: number,
      alreadyPercent: boolean)` — para `delta_kcal` (ya es %, solo formatea con
      signo) y `delta_volume` (fracción, ×100 antes de formatear) —
      mobile/src/features/checkin/format.ts
      → implementado como dos funciones separadas (formatKcalPercent/formatVolumePercent)
      en vez de una con flag, más claro en los call sites.
- [x] 6-10. `mobile/src/app/(app)/checkin.tsx` — pantalla completa en un único
      componente cohesivo (dividirla en 5 ficheros de React habría fragmentado
      el componente sin necesidad real):
      - Carga: `Promise.all([prepareCheckin(), listCheckins(), listAdjustments()])`;
        si existe checkin de la semana actual, vista de resumen en vez de formulario.
      - Formulario: `OptionGroup` para las 6 escalas (energy/hunger/sleep/adherence/
        digest_bloating/digest_transit) + `Field` para weight/workouts_done/rpe/
        performance; `workouts_planned` mostrado como referencia en el eyebrow, no
        precargado como valor.
      - Molestia nueva: toggle + campos zona/nota; `createInjury` best-effort tras
        el `createCheckin` (no bloquea el flujo si falla).
      - Envío y resultado: `createCheckin` → muestra `adjustment.notes`/`rule`/
        porcentajes formateados, o mensaje neutro si `adjustment` es `null`; error
        de red capturado con mensaje genérico (patrón de `onboarding.tsx`).
      - Disclaimer clínico: visible si `rule === 'R10'` o si `digest_transit` está
        fuera del rango normal (3-5) en el formulario en curso.
      → typecheck limpio, lint limpio (0 errores/warnings).
- [x] 11. `mobile/src/features/checkin/checkin-form.test.tsx`: test de la lógica
      de estado con `@testing-library/react-native` — mockear `checkins.ts`
      (`prepareCheckin`, `createCheckin`, `listCheckins`, `listAdjustments`);
      casos: (a) sin checkin previo → muestra formulario, (b) checkin ya hecho
      esta semana → muestra resumen sin formulario, (c) envío exitoso con
      adjustment → muestra notes/rule, (d) envío exitoso sin adjustment → mensaje
      neutro — mobile/src/features/checkin/checkin-form.test.tsx
      → 5/5 pasan. Requirió añadir `moduleNameMapper` para `*.css` en la config
      de jest (primer test que renderiza una pantalla real, que importa
      `global.css` vía `theme.ts` — jest no sabe parsear CSS). Nuevo
      `jest.css-mock.js`. También necesitó `waitFor(..., { timeout: 3000 })` en
      el caso de render más pesado (formulario completo con 7 OptionGroup).
- [x] 12. Verificación completa: `npm test` (suite completa) + `npm run typecheck`
      + `npm run lint` — confirmar verde; `npx expo export --platform web` para
      confirmar que el bundle compila con la pantalla nueva
      → 6 suites / 37 tests verde; typecheck limpio; lint 0/0; bundle web
      compila incluyendo /checkin y /(app)/checkin (877 módulos, 15 rutas).

## Review round 1 — fix aplicado
Blocker encontrado por `/nova-review`: el disclaimer clínico (a) ignoraba
`digest_bloating` (solo miraba `digest_transit`), y (b) en la vista de resumen
leía el estado del formulario vacío en vez de los datos históricos del checkin.

Fix: extraído `mobile/src/features/checkin/clinical.ts` (`needsClinicalDisclaimer`)
como fuente única de verdad, replicando la condición exacta de R10 del backend
(`digest_bloating >= 2` OR `digest_transit` fuera de 3-5 OR `rule === 'R10'`).
Aplicado por separado a `showOutcomeDisclaimer` (lee `outcome.checkin`, el
histórico real) y `showFormDisclaimer` (lee el `form` en curso) —
`mobile/src/app/(app)/checkin.tsx`.

2 tests de regresión añadidos en `checkin-form.test.tsx` cubriendo exactamente
el caso que encontró el review (bloating alto bajo regla no-R10, con/sin
disclaimer). También aplicada la sugerencia menor del color hardcodeado
(reusar `#d14343` ya existente en vez de un tercer tono de rojo).

Verificado: 39/39 tests (7/7 en checkin-form), typecheck limpio, lint limpio,
bundle web compila.
