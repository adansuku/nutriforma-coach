# Plan + tasks: NUTRI-003

## Strategy
Instalar `jest-expo` (versión emparejada al SDK 57 vía `expo install`) +
`@testing-library/react-native` + `@types/jest`, configurar el preset y los
scripts, y crear el workflow de CI. Luego escribir las 4 suites (client,
storage, auth/context, base-url ya existe) mockeando SecureStore/fetch con
`jest.mock`. Cada suite se ejecuta y pasa antes de seguir. Cerrar el "Gap" de
`conventions.md`.

## Files to touch
- `mobile/package.json`: devDeps (jest-expo, @testing-library/react-native, @types/jest) + scripts `test`, `test:ci`, `typecheck`; clave `jest` (preset).
- `mobile/tsconfig.json`: quitar el `exclude` de `*.test.ts` (jest provee los tipos vía @types/jest).
- `context/conventions.md`: reescribir la sección "Gap" (ya no aplica) y la nota de la sección Tests.

## New files
- `mobile/.nvmrc`: `22`.
- `mobile/jest.setup.js`: setup de testing-library si hace falta (matchers/cleanup).
- `.github/workflows/mobile-ci.yml`: jobs typecheck + lint + test, `paths: ["mobile/**", ".github/workflows/mobile-ci.yml"]`.
- `mobile/src/api/client.test.ts`, `mobile/src/api/storage.test.ts`, `mobile/src/auth/context.test.tsx`.

## Safety net
- Reversibility: todo aditivo (nuevas devDeps, nuevos ficheros, nuevo workflow); revertible con el commit. No toca código de producto salvo el tsconfig.
- What can break: el `exclude` del tsconfig se quita → si `@types/jest` no está, `tsc` fallaría en los `.test.ts`. Mitigación: instalar @types/jest en la misma tarea.
- Rollback plan: revertir el commit; el workflow nuevo no afecta a backend-ci.

## Characterization tests (or verification)
La infra ES el entregable; no hay código de producto que caracterizar antes.
El único cambio de producto (tsconfig) se valida con `npm run typecheck`.
- [x] Antes de tocar tsconfig: confirmar que `base-url.test.ts` existe y que su import resuelve.

## Tasks (15–60 min)
- [x] 1. Instalar el runner: `cd mobile && npx expo install jest-expo` (versión SDK 57) y `npm i -D @testing-library/react-native @types/jest jest`. Verificar versiones resueltas en package.json. → jest-expo@57.0.2, jest@29.7.0, RTL@13.3.3. Resuelto conflicto de peer deps fijando `react-test-renderer@19.2.3` a la React del proyecto (sin --force).
- [x] 2. Configurar jest en `package.json`: clave `"jest": { "preset": "jest-expo", "setupFilesAfterEnv": ["<rootDir>/jest.setup.js"], "transformIgnorePatterns": [...] }` (usar el transformIgnorePatterns recomendado por jest-expo para RN/expo). Scripts: `test`, `test:ci` (`jest --ci`), `typecheck` (`tsc --noEmit`). → transformIgnorePatterns heredado del preset (ya lo trae); jest-expo movido a devDependencies.
- [x] 3. `jest.setup.js`: importar los matchers de `@testing-library/react-native` si la versión los requiere; cleanup automático. Dejar mínimo si el preset ya cubre. → RTL v13 integra matchers/cleanup; el setup solo filtra el warning de carga de base-url.ts (esperado en test).
- [x] 4. `mobile/.nvmrc` = `22`. Quitar el bloque `exclude` de `tsconfig.json` (los `.test.ts` vuelven al `tsc`, ya con tipos de @types/jest). → añadido `"types": ["jest"]` al tsconfig (el base de expo no auto-cargaba @types/jest con moduleResolution bundler).
- [x] 5. Verificar que el test ya existente pasa: `npm test -- base-url` → verde. Y `npm run typecheck` sin errores (los `.test.ts` ya con globals de jest). → 6/6 pasan, tsc limpio, salida sin ruido.
- [x] 6. `src/api/storage.test.ts`: mockear `expo-secure-store` (jest.mock) y `Platform.OS`; rama web (jsdom `localStorage`) y nativa (SecureStore) para `saveToken`/`getToken`/`clearToken`. → 6 tests; `localStorage` stub (el env de test no tiene DOM).
- [x] 7. `src/api/client.test.ts`: mockear `global.fetch` y `./storage`; cabeceras JSON, bearer adjunto cuando hay token, captura del token de la cabecera `Authorization` de respuesta, `204` sin cuerpo, mapeo `{error}`→`ApiError` con status. → 9 tests (`globalThis.fetch`, no `global`).
- [x] 8. `src/auth/context.test.tsx`: con `@testing-library/react-native` + mocks de `@/api/auth`, `@/api/profile`, `@/api/storage`; restaura sesión al arrancar si hay token (`me()` + `hasProfile`), y `useAuth()` lanza fuera del provider. → 6 tests (renderHook + waitFor).
- [x] 9. Ejecutar la suite completa: `npm test` → 4 suites verdes; `npm run typecheck` limpio; `npm run lint` sin errores nuevos. → 27 tests verdes; typecheck limpio; lint 0 errores/0 warnings. Arreglados 2 errores de lint preexistentes de verdad (use-color-scheme.web via useSyncExternalStore; plan.tsx fetch-on-mount) + eslint instalado.
- [x] 10. `.github/workflows/mobile-ci.yml`: `on push/pull_request` con `paths` de mobile; `setup-node@v4` con node-version-file `mobile/.nvmrc` + cache npm; jobs typecheck + lint + test (`npm ci`, `npm run typecheck`, `npm run lint`, `npm run test:ci`). `defaults.run.working-directory: mobile`. → 2 jobs (check + test); `npm ci --dry-run` OK (lockfile en sync).
- [x] 11. `context/conventions.md`: reescribir la sección "Gap" y la nota de "Tests" para reflejar que mobile ya tiene runner + CI. → "Gap" eliminado; nueva sección "Tests — mobile".
- [x] 12. Verificación final: revisar el YAML del workflow (paths, working-directory, comandos) y confirmar que un cambio solo-backend no lo dispararía. → YAML válido; paths mobile/** aislados de backend/**.
