<!-- Keep this spec ≤ 60 lines. Bullets and tables, not prose. It's loaded on every nova-build turn. -->
# NUTRI-004: API base URL configurable (dispositivo real)

## Story
Como desarrollador/tester, quiero que la app resuelva sola la URL del backend en cada entorno, para poder probar en web, simulador y móvil físico sin editar código.

## Goal
Que `API_BASE` apunte al backend correcto en web, simulador iOS, emulador Android y dispositivo físico, con `EXPO_PUBLIC_API_BASE` con prioridad.

## Context
`mobile/src/api/client.ts` tiene un ternario muerto (ambas ramas → `localhost:5002`). En un móvil físico `localhost` es el propio teléfono → la app no puede hablar con el backend. Solo funciona en web/simulador.

## Scope
### In scope
- Extraer la resolución a una función pura testeable `resolveApiBase()`.
- Orden: `EXPO_PUBLIC_API_BASE` → detección por plataforma → default.
- Plataforma (dev): web/iOS-sim → `localhost:5002`; Android emu → `10.0.2.2:5002`; device físico → IP LAN del host de Expo (`expo-constants` `hostUri`) : 5002.
- Fallback: `localhost:5002` + `console.warn` en dev si no se pudo resolver la IP.
- Eliminar el ternario muerto; criterio explícito y comentado.
- Documentar en `mobile/README.md` cómo apuntar a otro backend.
- Test unitario de `resolveApiBase()` (función pura, inputs simulados).

### Out of scope
- URLs de staging/producción reales — NUTRI-015 (Kamal).
- Infra completa de tests (jest) — NUTRI-003; aquí solo la función pura + verificación.

## Closed decisions
- Resolución: env → plataforma → default (localhost).
- Android emulador usa `10.0.2.2`; device físico deriva la IP del `hostUri` de Expo.
- Fallback = localhost + warning en dev (no lanzar error). La URL de prod la fija `EXPO_PUBLIC_API_BASE` hasta NUTRI-015.
- `EXPO_PUBLIC_API_BASE` siempre gana.
- Extraer `resolveApiBase()` como función pura + test unitario ahora (sin depender de NUTRI-003: si no hay runner, verificar la lógica con un script node puntual y dejar el test escrito para cuando jest exista).

## Expected behavior
- Normal: cada entorno resuelve su URL correcta automáticamente.
- Edge: sin `hostUri` disponible en device → fallback a localhost + warning.
- Failure: `EXPO_PUBLIC_API_BASE` siempre tiene prioridad y anula la detección.

## Expected output
`API_BASE` resuelto correctamente por entorno; sin rama muerta; función pura testeable; README documentado.

## Success criteria
- La app conecta desde Expo web, simulador iOS, emulador Android y móvil físico en la misma red, sin tocar código.
- `EXPO_PUBLIC_API_BASE` tiene prioridad sobre todo.
- No queda ninguna rama muerta en la resolución.

## Architectural impact
- Affected services: mobile.
- Referenced decisions: none.
- Requires a new decision?: no

## Verification without automated tests
### Manual flow
1. Expo web: la app conecta a localhost:5002 (registro/login funciona) — ya validado en NUTRI-001.
2. Simular `resolveApiBase()` con inputs (web / android / device con hostUri / sin hostUri / con env) y comprobar la salida esperada (script node o test).
3. `tsc --noEmit` sin errores; bundle web OK.

### What to check
- UI/API: la app en Expo web sigue conectando al backend (no romper lo que ya funciona).
- Código: `resolveApiBase()` devuelve la URL correcta para cada combinación de inputs; sin ternario muerto.

## Risks
- `hostUri` de Expo puede venir en formatos distintos (con puerto de Metro): parsear solo el host, forzar el puerto 5002. Mitigación: extraer host con regex y test que lo cubra.
- No romper Expo web (el caso ya en uso): test/verificación del caso web primero.
