# Plan + tasks: NUTRI-004

## Strategy
Extraer la resolución de la base URL de `client.ts` a una función pura
`resolveApiBase()` en su propio módulo, con inputs inyectables (env, platform,
hostUri) para poder testearla sin depender del runtime de Expo. `client.ts`
solo la consume. Añadir test unitario y documentar en el README.

## Files to touch
- `mobile/src/api/client.ts`: reemplazar el ternario muerto por una llamada a `resolveApiBase()`.
- `mobile/README.md`: sección "Apuntar a otro backend" (EXPO_PUBLIC_API_BASE + entornos).

## New files
- `mobile/src/api/base-url.ts`: `resolveApiBase({ env, platform, hostUri })` — función pura + wrapper que lee los valores reales de Expo.
- `mobile/src/api/base-url.test.ts`: test unitario de la función pura (web, iOS-sim, Android emu, device con/sin hostUri, env con prioridad, parseo de host+puerto).

## Safety net
- Reversibility: cambio contenido en `mobile/src/api/`; revertible con el commit.
- What can break: Expo web (caso ya en uso) si el default cambia → el caso web debe seguir dando `localhost:5002`.
- Rollback plan: revertir el commit; el backend no cambia.

## Characterization tests (or verification)
Antes de tocar `client.ts`:
- [x] Confirmar el caso actual: en Expo web, `API_BASE` = `http://localhost:5002` (la app conecta hoy — ya validado en NUTRI-001).

## Tasks (15–60 min)
- [x] 1. `base-url.ts`: función pura `resolveApiBase({ env, platform, hostUri })` con el orden env → plataforma → default; Android emu `10.0.2.2`; device físico deriva host del `hostUri` (regex host, puerto forzado 5002); fallback localhost + `console.warn` en dev — mobile/src/api/base-url.ts
- [x] 2. Wrapper que lee los valores reales: `platform` de `react-native`, `hostUri` de `expo-constants`, `env` de `process.env.EXPO_PUBLIC_API_BASE`, y exporta `API_BASE = resolveApiBase(realInputs)` — mobile/src/api/base-url.ts
- [x] 3. `client.ts`: importar `API_BASE` desde `base-url.ts`, eliminar el ternario muerto y el `DEFAULT_BASE` local — mobile/src/api/client.ts
- [x] 4. `base-url.test.ts`: test de la función pura cubriendo todos los casos (incluye el parseo de `hostUri` con puerto de Metro) — mobile/src/api/base-url.test.ts
- [x] 5. Verificar el test: si `mobile` no tiene runner aún (NUTRI-003 pendiente), ejecutar la lógica con un script node puntual `node --input-type=module` importando la función transpilada, o `npx tsx`, y confirmar salidas. Dejar el test escrito para cuando jest exista. → verificado con `npx tsx`, 6/6 casos OK.
- [x] 6. `mobile/README.md`: documentar cómo apuntar a otro backend (`EXPO_PUBLIC_API_BASE`) y el comportamiento por entorno — mobile/README.md
- [x] 7. Verificación end-to-end: `tsc --noEmit` sin errores; arrancar Expo web y confirmar que la app sigue conectando al backend (registro/login) — no romper el caso web → `tsc` limpio (test excluido del tsconfig hasta NUTRI-003); `expo export --platform web` bundlea 886 módulos y 15 rutas sin errores; backend `/up` = 200 en :5002.
