# NUTRI-009: Progreso y medidas en la app móvil

- **Área:** mobile · **Tipo de rama:** `feature`
- **Prioridad:** 🟠 media

## Problema

El backend expone `GET|POST /v1/measurements` y `GET /v1/progress`
(con `ProgressQuery` detrás). La pantalla `src/app/(app)/progress.tsx` existe
pero no consume nada de eso.

Sin registro de medidas, además, el motor pierde señal: el peso alimenta las
reglas de tendencia (R1 estancamiento, R3 pérdida demasiado rápida).

## Objetivo

Que el usuario registre sus medidas y vea su evolución.

## Alcance

### Dentro
- `mobile/src/api/measurements.ts`: `listMeasurements()`, `createMeasurement()`,
  `getProgress()` + tipos.
- Registro de medidas (peso y las que defina el contrato).
- Gráficas de evolución — peso y las series que devuelva `/progress`.
- Estado vacío cuidado: un usuario nuevo no tiene historial y la pantalla debe
  invitar a registrar, no parecer rota.
- Tests (requiere NUTRI-003).

### Fuera
- Integración con básculas o wearables.
- Fotos de progreso.

## Criterios de aceptación
- Se puede registrar una medida y aparece de inmediato en la gráfica.
- `/progress` alimenta la evolución mostrada.
- Con cero medidas la pantalla muestra un estado vacío con llamada a la acción.

## Notas
- Diseño y microanimaciones según `docs/08-diseno/` — respetar
  `prefers-reduced-motion`.
- Para las gráficas, elegir librería compatible con RN 0.86 / Expo 57 y
  React Compiler activado.
- ⚠️ Leer https://docs.expo.dev/versions/v57.0.0/ antes de escribir código
  (`mobile/AGENTS.md`).
