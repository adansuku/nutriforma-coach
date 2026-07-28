# Plan + tasks: NUTRI-009

## Strategy
De abajo arriba: primero la capa API (`measurements.ts`, con tests, patrón
`checkins.ts`), luego el componente de gráfica reutilizable (aislado,
testeado con datos sintéticos antes de conectarlo a la pantalla), después
la pantalla completa (carga → estado vacío / gráficas → formulario), y por
último el test de pantalla. `react-native-svg` se instala primero y se
verifica con el bundle web antes de construir nada encima.

## Files to touch
- `mobile/src/app/(app)/progress.tsx`: reemplazar el stub por el flujo real.
- `mobile/package.json`: nueva dependencia `react-native-svg` (vía `expo install`).

## New files
- `mobile/src/api/measurements.ts`: tipos `Measurement`, `MeasurementInput`,
  `ProgressPoint`, `ProgressSeries` + `listMeasurements()`,
  `createMeasurement(input)`, `getProgress({ from?, to? })`.
- `mobile/src/api/measurements.test.ts`: tests de la capa API.
- `mobile/src/features/progress/line-chart.tsx`: componente de gráfica de
  línea sobre `react-native-svg`, recibe `ProgressPoint[]` + color, sin
  lógica de red.
- `mobile/src/features/progress/line-chart.test.tsx`: tests con datos
  sintéticos (vacío, un punto, varios puntos).
- `mobile/src/features/progress/progress-screen.test.tsx` (o ubicarlo junto
  al resto de tests de pantalla, a decidir en build): test de la pantalla
  completa, patrón `checkin-form.test.tsx`.

## Safety net
- Reversibility: pantalla nueva reemplaza un stub sin lógica — revertible
  con el commit; no toca backend ni otras pantallas.
- What can break: nada existente — `progress.tsx` no tenía lógica previa
  que romper. `react-native-svg` es una dependencia nueva — verificar que no
  rompe el bundle web existente.
- Rollback plan: revertir el commit; el stub anterior no tenía comportamiento
  que preservar.

## Characterization tests (or verification)
No hay lógica de producto previa en `progress.tsx` que caracterizar (stub
estático). No aplica.

## Tasks (15–60 min)
- [x] 1. Instalar `react-native-svg` vía `npx expo install react-native-svg`
      (resuelve la versión compatible con SDK 57, no una versión arbitraria)
      — mobile/package.json → instalada 15.15.4.
- [x] 2. Verificar que la instalación no rompe nada: `npm run typecheck` +
      `npx expo export --platform web` (mismo patrón de verificación usado
      en tickets anteriores para dependencias nuevas)
- [x] 3. `mobile/src/api/measurements.ts`: tipos `Measurement` (`id, date,
      weight, body_fat_pct, measurements, photo_url`, todos nullable salvo
      `id`), `MeasurementInput` (`date?, weight?, body_fat_pct?,
      measurements?, photo_url?`), `ProgressPoint` (`date, value`),
      `ProgressSeries` (`weight, adherence, performance, energy`, cada uno
      `ProgressPoint[]`). Funciones: `listMeasurements()` GET
      `/measurements`, `createMeasurement(input)` POST `/measurements` body
      `{ measurement: input }`, `getProgress({ from?, to? })` GET
      `/progress` con query string opcional — mobile/src/api/measurements.ts
- [x] 4. `mobile/src/api/measurements.test.ts`: tests mockeando
      `global.fetch`/`./storage` (patrón `client.test.ts`/`checkins.test.ts`)
      — cubrir `listMeasurements`, `createMeasurement` (verificar el wrapper
      `{ measurement: ... }`), `getProgress` sin params y con
      → 4/4 pasan.
      `from`/`to` (verificar la query string) —
      mobile/src/api/measurements.test.ts
- [x] 5. `mobile/src/features/progress/line-chart.tsx`: componente puro
      `<LineChart data={ProgressPoint[]} color={string} />` sobre
      `react-native-svg` (`<Svg><Path>` para la línea, escalado simple
      min/max de los valores al alto/ancho del contenedor); manejo
      defensivo de `data.length === 0` (no renderizar, o renderizar vacío
      sin fallar) y `data.length === 1` (punto único, sin línea que trazar)
      — mobile/src/features/progress/line-chart.tsx
      → también maneja rango cero (todos los valores idénticos).
- [x] 6. `mobile/src/features/progress/line-chart.test.tsx`: tests con
      datos sintéticos — vacío no rompe, un punto no rompe, varios puntos
      → 4/4 pasan, confirma react-native-svg funciona en el entorno jest.
- [x] 7-9. `mobile/src/app/(app)/progress.tsx` — pantalla completa en un
      único componente cohesivo (dividirla en 3 ficheros de React habría
      fragmentado el componente sin necesidad, mismo criterio que NUTRI-008):
      - Carga: `Promise.all([listMeasurements(), getProgress()])`; sin
        medidas → tarjeta de estado vacío ("Aún no tienes medidas").
      - Gráficas: una tarjeta `LineChart` por serie con datos (vacías se
        omiten, no rompen las demás); animación de entrada `Animated.View`
        + `FadeIn` de Reanimated, condicionada a `useReducedMotion()` (sin
        precedente propio en el código de la app — el único `Collapsible`
        existente es del scaffold original de Expo, no del patrón real; se
        usa el hook nativo de Reanimated en vez de reinventar la detección).
      - Formulario: peso (obligatorio, botón deshabilitado sin él),
        `body_fat_pct` opcional, fecha = hoy automática (sin campo visible,
        criterio de aceptación no pide seleccionar fecha); tras guardar,
        re-fetch de `listMeasurements`+`getProgress` (no append manual) para
        que la gráfica refleje el dato real devuelto por el servidor;
        error de red con mensaje genérico, campos no se limpian si falla.
      — mobile/src/app/(app)/progress.tsx
- [x] 10. Verificar manualmente el typecheck/lint tras la pantalla
      completa: `npm run typecheck` + `npm run lint`
      → ambos limpios.
- [x] 11. `mobile/src/features/progress/progress-screen.test.tsx`: test de
      la pantalla completa con `@testing-library/react-native` — mockear
      `measurements.ts`; casos: (a) sin medidas → estado vacío con CTA,
      (b) con medidas y series → gráficas visibles, (c) envío exitoso →
      la gráfica de peso refleja el nuevo dato (verificar que se
      re-consulta `getProgress` tras el submit) —
      mobile/src/features/progress/progress-screen.test.tsx
      → 5/5 pasan. Bloqueante de infraestructura resuelto: `jest.mock`
      manual de `react-native-reanimated` en `jest.reanimated-setup.js`
      (stub mínimo de `useReducedMotion`/`FadeIn`/`Animated.View`, sin
      pasar por los `mock.js` reales de reanimated/worklets, que arrastran
      un import nativo). Bug real encontrado y corregido de paso: `Field`
      (mobile/src/components/ui/field.tsx) no exponía `accessibilityLabel`
      en el `TextInput` — añadido.
- [x] 12. Verificación completa: `npm test` (suite completa) + `npm run
      typecheck` + `npm run lint` — confirmar verde; `npx expo export
      --platform web` para confirmar que el bundle compila con la
      pantalla nueva y la dependencia `react-native-svg`
