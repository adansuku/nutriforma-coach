# NUTRI-003: Infraestructura de tests + CI para mobile

- **Área:** mobile · **Tipo de rama:** `chore`
- **Prioridad:** 🔴 alta (deuda que crece con cada ticket de app)

## Problema

`CLAUDE.md` dice: *"Sin tests no se da por hecha una funcionalidad"*. Hoy eso
solo se cumple en el backend:

- `mobile/package.json` no tiene runner de tests (ni jest, ni vitest). Cero tests.
- `.github/workflows/backend-ci.yml` está limitado a `paths: ["backend/**"]`.
  **No hay ningún workflow para `mobile/`**: ni tests, ni typecheck, ni lint.
- `context/conventions.md` documenta esto explícitamente como un hueco.

Cada ticket de app que entra (NUTRI-001 incluido) aumenta la superficie sin red.

## Objetivo

Que `mobile/` tenga el mismo listón que `backend/`: tests obligatorios y CI que
bloquee el merge.

## Alcance

### Dentro
- Runner de tests para Expo/RN — `jest-expo` es el camino estándar.
- `@testing-library/react-native` para componentes y pantallas.
- Scripts: `npm test`, `npm run typecheck` (`tsc --noEmit`), `npm run lint` (ya existe `expo lint`).
- Workflow `.github/workflows/mobile-ci.yml` con `paths: ["mobile/**", …]`:
  typecheck + lint + tests.
- Tests iniciales sobre lo que ya existe y es crítico:
  - `src/api/client.ts` — cabeceras, bearer, captura del token de respuesta,
    204 sin cuerpo, mapeo de error a `ApiError`.
  - `src/api/storage.ts` — rama web vs nativa.
  - `src/auth/context.tsx` — restauración de sesión al arrancar, `useAuth` lanza
    fuera del provider.
- Actualizar la sección "Gap" de `context/conventions.md` al cerrarlo.

### Fuera
- Tests E2E (Detox/Maestro) — ticket aparte si se quiere.
- Cobertura mínima obligatoria: primero que exista la infra.

## Criterios de aceptación
- `npm test` pasa en local y en CI.
- El workflow falla si `tsc --noEmit` da error o si un test rompe.
- `context/conventions.md` ya no declara el hueco de tests en mobile.

## Notas
- Ojo con las versiones: React 19.2 / RN 0.86 / Expo 57 son recientes; usar la
  versión de `jest-expo` que corresponda al SDK 57 y no la última a ciegas.
