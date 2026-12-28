<!-- Keep this spec ≤ 60 lines. Bullets and tables, not prose. It's loaded on every nova-build turn. -->
# NUTRI-009: Progreso y medidas en la app móvil

## Story
Como usuario, quiero registrar mis medidas y ver mi evolución en gráficas, para saber si el plan está funcionando y que el motor tenga la señal de peso que necesita para R1/R3.

## Goal
Formulario de registro de medidas + gráficas de evolución (peso, adherencia, rendimiento, energía) consumiendo `POST /v1/measurements` y `GET /v1/progress`; estado vacío cuidado para usuarios sin historial.

## Context
Backend listo. `progress.tsx` es un stub estático. Hallazgos clave de la investigación:
- `GET /v1/progress` solo devuelve **4 series reales**: `weight`, `adherence`, `performance`, `energy` — la documentación menciona series de microbiota (`digest_bloating`, `fiber_per_day`, `plants_per_week`) que **no existen en `ProgressQuery`**. Construir contra las 4 reales.
- `body_fat_pct` y `measurements` (jsonb, medidas corporales libres) se aceptan en `POST /measurements` pero no se agregan en ninguna serie de `/progress`.
- No hay ninguna librería de gráficas instalada. Expo SDK 57 tiene **New Architecture obligatoria** (no desactivable).
- `POST /v1/measurements` va envuelto en `{ measurement: {...} }`, igual que el resto de la API.

## Scope
### In scope
- `mobile/src/api/measurements.ts`: tipos `Measurement`, `MeasurementInput`, `ProgressPoint`, `ProgressSeries`; funciones `listMeasurements()`, `createMeasurement(input)`, `getProgress({ from?, to? })` — mismo patrón que `checkins.ts`.
- Formulario de registro: peso (obligatorio para que R1/R3 tengan señal), fecha (default hoy), `body_fat_pct` opcional. Reusar `Field`.
- Gráficas de evolución de las 4 series reales (`weight`, `adherence`, `performance`, `energy`) con **`react-native-svg` + componente de línea propio** (sin librería de gráficas de terceros).
- Estado vacío: sin medidas → tarjeta invitando a registrar la primera, no una gráfica vacía/rota.
- Tras registrar una medida, refrescar `/progress` para que aparezca de inmediato (criterio de aceptación explícito).
- Microanimación de entrada de la gráfica (reveal), respetando `prefers-reduced-motion` (patrón ya usado en `collapsible.tsx` con Reanimated `FadeIn`).
- Tests: `measurements.test.ts` (patrón de `checkins.test.ts`) + test de pantalla (patrón de `checkin-form.test.tsx`) cubriendo estado vacío, carga con datos, envío exitoso.

### Out of scope
- `body_fat_pct`/`measurements` (jsonb) en gráficas — se registran pero no se grafican esta iteración (no hay serie de backend que los agregue; agregarlo client-side duplicaría lógica que debería vivir en `ProgressQuery`).
- Series de microbiota (`digest_bloating`, `fiber_per_day`, `plants_per_week`) — no implementadas en el backend, fuera de scope.
- Fotos de progreso, integración con básculas/wearables (ya excluido en el ticket).
- `victory-native`/Skia — descartado por riesgo de compatibilidad de peer-dependency sin verificar contra RN 0.86.

## Closed decisions
- **Librería de gráficas: `react-native-svg` + componente de línea propio.** Es la única opción con soporte explícito de Expo para SDK 57 documentado; menor superficie de riesgo bajo New Architecture obligatoria. Se instala vía `npx expo install react-native-svg`.
- **`body_fat_pct`/`measurements` fuera de las gráficas** por ahora — se capturan en el formulario (el POST ya los acepta) pero no se visualizan hasta que `ProgressQuery` los agregue en el backend (ticket futuro si se decide).
- Construir contra las 4 series reales de `/progress`, no las de la documentación (que incluye microbiota no implementada).

## Expected behavior
- Normal: usuario registra peso → aparece inmediatamente en la gráfica de peso.
- Edge: usuario sin medidas → estado vacío con CTA "Registra tu primera medida", no gráfica rota/vacía.
- Edge: alguna serie sin datos (p. ej. `energy` vacía si nunca hizo check-in) → esa gráfica no se muestra o muestra su propio estado vacío, sin romper las demás.
- Failure: error de red al registrar → mensaje genérico en español (patrón `onboarding.tsx`/`checkin.tsx`), el formulario no pierde los datos introducidos.

## Expected output
Pantalla `(app)/progress.tsx` funcional con formulario + gráficas; `mobile/src/api/measurements.ts` nuevo; tests de API y de pantalla.

## Success criteria
- Se puede registrar una medida y aparece de inmediato en la gráfica (sin recargar la app).
- `/progress` alimenta la evolución mostrada (peso, adherencia, rendimiento, energía).
- Con cero medidas la pantalla muestra un estado vacío con llamada a la acción.

## Architectural impact
- Affected services: mobile (principal), backend (solo lectura/contrato, sin cambios).
- Referenced decisions: none.
- Requires a new decision?: no.

## Verification without automated tests
### Manual flow
1. Usuario nuevo sin medidas → pestaña Progreso muestra estado vacío con CTA.
2. Registrar una medida (peso) → confirmar que aparece en la gráfica de peso sin recargar.
3. Usuario con checkins previos (adherencia/rendimiento/energía) → confirmar que esas gráficas muestran datos reales.
### What to check
- El reveal de la gráfica respeta `prefers-reduced-motion` (verificar con la preferencia de accesibilidad activada en el simulador/dispositivo).
- Tema claro/oscuro: la gráfica usa `useColors()`, no colores hardcodeados.
- El formulario no permite enviar sin peso (o al menos algún dato), consistente con que el peso es el campo con más peso semántico para el motor.

## Risks
- `react-native-svg` recién instalado sin precedente en el repo — verificar compilación web (`expo export --platform web`) tras instalarlo, igual que se hizo con otras dependencias nuevas.
- Un componente de gráfica hecho a mano puede acumular casos borde (una sola muestra, valores negativos improbables, fechas desordenadas) — mitigado con datos ya ordenados por el backend (`ProgressQuery` ordena por `date`) y manejo defensivo de arrays vacíos/de un solo punto.
