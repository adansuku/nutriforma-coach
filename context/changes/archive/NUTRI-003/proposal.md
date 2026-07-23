<!-- Keep this spec ≤ 60 lines. Bullets and tables, not prose. It's loaded on every nova-build turn. -->
# NUTRI-003: Infraestructura de tests + CI para mobile

## Story
Como equipo, quiero que `mobile/` tenga runner de tests y CI que bloquee el merge, para que ningún ticket de app entre sin red de tests (hoy solo el backend la tiene).

## Goal
`mobile/` al mismo listón que `backend/`: `npm test` + `npm run typecheck` en local y en CI; el workflow falla si `tsc` o un test rompen.

## Context
- `mobile/package.json` no tiene runner (ni jest ni vitest); cero tests.
- No hay workflow de CI para `mobile/` (`backend-ci.yml` está scopeado a `backend/**`).
- `context/conventions.md` declara este hueco explícitamente (sección "Gap").
- `base-url.test.ts` (NUTRI-004) ya está escrito y espera runner.

## Scope
### In scope
- Runner `jest-expo` (versión compatible con SDK 57 vía `npx expo install`, no la última a ciegas) + `@testing-library/react-native` + `@types/jest`.
- Scripts en `package.json`: `test`, `test:ci`, `typecheck` (`tsc --noEmit`). `lint` ya existe.
- Config jest (`preset: jest-expo`, `jest.config.js` o clave en package.json) + quitar el `exclude` de `*.test.ts` del tsconfig (jest ya provee los tipos).
- `mobile/.nvmrc` con Node 22 LTS.
- Workflow `.github/workflows/mobile-ci.yml` con `paths: ["mobile/**", ".github/workflows/mobile-ci.yml"]`: typecheck + lint + test.
- Tests iniciales: `api/client.ts`, `api/storage.ts`, `auth/context.tsx`, y activar `api/base-url.test.ts`.
- Cerrar la sección "Gap" de `context/conventions.md`.

### Out of scope
- E2E (Detox/Maestro) — ticket aparte.
- Umbral de cobertura obligatorio — primero que exista la infra.

## Closed decisions
- Mocks: `jest.mock` manual (`expo-secure-store`, `global.fetch`); sin MSW.
- `storage.ts`: testear rama web (jsdom `localStorage`) y nativa (`SecureStore` mockeado).
- Node fijado a 22 LTS vía `.nvmrc`, usado en dev y en `mobile-ci.yml`.
- Versión de `jest-expo` resuelta por `npx expo install jest-expo` (compatible SDK 57).
- Tests iniciales: los 3 del backlog + `base-url` (ya escrito).

## Expected behavior
- `npm test` verde en local y CI; `npm run typecheck` sin errores.
- CI falla si `tsc --noEmit` da error o si un test rompe.
- Un PR que toca solo `backend/` NO dispara el workflow de mobile (y viceversa).

## Expected output
Runner + config + `.nvmrc` + workflow CI + 4 suites de tests pasando; `conventions.md` sin el "Gap".

## Success criteria
- `npm test` pasa en local y en CI.
- El workflow falla ante error de `tsc` o test roto.
- `context/conventions.md` ya no declara el hueco de tests en mobile.

## Architectural impact
- Affected services: mobile.
- Referenced decisions: none.
- Requires a new decision?: no (elecciones cerradas arriba; ninguna cambia un patrón establecido).

## Verification without automated tests
### Manual flow
1. `cd mobile && npm test` → 4 suites verdes.
2. `npm run typecheck` → sin errores.
3. Simular el CI en local (mismos comandos que el workflow) o abrir un PR que toque `mobile/` y comprobar que el workflow corre y bloquea si algo falla.

### What to check
- El preset `jest-expo` transpila TS/JSX y RN sin errores.
- `client.ts`: cabeceras JSON, bearer, captura del token de respuesta, 204 sin cuerpo, mapeo de error a `ApiError`.
- `storage.ts`: rama web vs nativa. `auth/context.tsx`: restaura sesión al arrancar, `useAuth` lanza fuera del provider.
- Los `paths:` del workflow filtran bien por carpeta.

## Risks
- Versiones recientes (React 19.2 / RN 0.86 / Expo 57): usar la `jest-expo` que empareje el SDK (mitigado con `npx expo install`).
- `@testing-library/react-native` puede requerir un jest setup para matchers: incluirlo en `jest.setup.js` si hace falta.
- Reanimated/expo módulos nativos en el entorno de test: el preset `jest-expo` ya trae los mocks; añadir `transformIgnorePatterns` si algún módulo no transpila.
