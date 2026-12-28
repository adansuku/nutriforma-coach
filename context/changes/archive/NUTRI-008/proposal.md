<!-- Keep this spec ≤ 60 lines. Bullets and tables, not prose. It's loaded on every nova-build turn. -->
# NUTRI-008: Check-in semanal en la app móvil

## Story
Como usuario con plan activo, quiero completar mi check-in semanal y ver qué ha ajustado el sistema y por qué, para que Nutriforma actúe como coach y no como generador estático.

## Goal
Cerrar el bucle: formulario de check-in → `POST /checkins` → pantalla de resultado con el ajuste aplicado en lenguaje claro (o "sin cambios" si no aplicó ninguna regla).

## Context
Backend listo (`/v1/checkins/prepare`, `/v1/checkins`, `/v1/adjustments`); `mobile/src/app/(app)/checkin.tsx` es un stub sin lógica. Hallazgos clave de la investigación previa:
- `delta_kcal` de `Adjustment` es **porcentaje** (no kcal absolutas) pese al nombre.
- `adjustment.notes` ya llega **traducido al español desde el backend** — el móvil solo lo renderiza.
- Solo se devuelve **un** ajuste gobernante (o `null`), nunca una lista.
- R11 no existe en el motor; `discomfort` (campo del checkin) no lo lee ninguna regla.
- `workouts_done` NO se precalcula en `/checkins/prepare` (pese a lo que dice `contrato-api.md`) — hay que pedirlo al usuario.
- Body de `POST /checkins` va envuelto en `{ checkin: {...} }` (como `profile:`).

## Scope
### In scope
- `mobile/src/api/checkins.ts`: tipos `Checkin`, `CheckinPrepare`, `Adjustment`, `CheckinInput`; funciones `prepareCheckin()`, `createCheckin(input)`, `listCheckins()`, `listAdjustments()` — mismo patrón que `plans.ts`/`profile.ts`.
- Formulario de check-in: escalas 1-5 (energy, hunger, sleep, adherence) con **etiquetas provisionales** marcadas en código como pendientes de validación del socio experto; peso; `workouts_done` (input manual, precargado con `workouts_planned` como referencia visual, no como valor); señales digestivas `digest_bloating` (0-3) y `digest_transit` (1-7, Bristol) con etiquetas propias; `rpe`/`performance` si aplica (RPE 1-10, opcional).
- Precarga con `GET /checkins/prepare` (week, weight, workouts_planned).
- Control "¿molestia nueva esta semana?" → si sí, pide zona/nota y llama `POST /profiles/injuries` (endpoint existente, independiente del payload del checkin). No usa el campo `discomfort` del checkin. R11 queda fuera de scope (bloqueado por NUTRI-002).
- Pantalla de resultado: si `adjustment` no es `null`, mostrar `notes` (ya en español) + `rule` + `delta_kcal`/`delta_volume` formateados como porcentaje; si es `null`, mensaje de "sin ajustes esta semana, sigue así".
- Estado "ya hiciste el check-in esta semana": si `GET /checkins` ya tiene un registro para la `week` actual, mostrar resumen en vez de formulario.
- Disclaimer clínico (texto de `enfoque-microbiota.md`) visible cuando se muestran señales digestivas o cuando R10 es el ajuste gobernante.
- Copy en español hardcodeado, siguiendo el patrón actual del resto de la app (sin librería i18n nueva).
- Tests con jest-expo (NUTRI-003 ya disponible): `checkins.ts` (mocks de fetch) + al menos el mapeo de estado (ya-hecho vs formulario).

### Out of scope
- Recordatorios push (ticket aparte, NUTRI-020).
- R11 / conexión discomfort↔reglas (NUTRI-002).
- Librería i18n real en mobile (decisión arquitectónica aparte si se decide más adelante).
- Manejo de conflicto 409 en semana duplicada (el backend hoy no lo devuelve limpio — se trata como error genérico de `ApiError`).

## Closed decisions
- Escalas 1-5: etiquetas provisionales en un diccionario local del módulo de check-in, comentadas como "PROVISIONAL, pendiente de validación del socio experto" (`docs/05-reglas/motor-reglas.md §5.5`).
- "Molestia nueva" reusa `POST /profiles/injuries` como acción independiente del payload del checkin; no toca `discomfort`.
- Sin i18n nuevo en mobile: `adjustment.notes` se renderiza tal cual (ya en español); el resto de copy hardcodeado en español, como el resto de pantallas `(app)/`.
- `delta_kcal`/`delta_volume` se muestran como porcentaje (`delta_kcal` ya es % directo; `delta_volume` es una fracción, mostrar `×100` con signo).

## Expected behavior
- Normal: usuario completa formulario → `POST /checkins` → si hay ajuste, ve el mensaje y el porcentaje; si no, ve confirmación neutra.
- Edge: semana ya completada → pantalla de resumen, no formulario.
- Edge: sin plan de entreno previo (`workouts_planned: 0`) → el formulario sigue funcionando, sin precarga de referencia.
- Failure: error de red/API → `ApiError` capturado, mensaje de error genérico en español (patrón ya usado en `onboarding.tsx`).

## Expected output
Pantalla `(app)/checkin.tsx` funcional con formulario, envío, y resultado; `mobile/src/api/checkins.ts` nuevo; tests de la capa API.

## Success criteria
- Un usuario con plan puede completar el check-in y recibir un `Adjustment` (o confirmación de "sin cambios").
- El resultado explica el ajuste en lenguaje natural (ya viene traducido del backend).
- Repetir el check-in en la misma semana muestra el estado "ya completado", no el formulario.

## Architectural impact
- Affected services: mobile (principal), backend (solo lectura/contrato, sin cambios).
- Referenced decisions: none.
- Requires a new decision?: no.

## Verification without automated tests
### Manual flow
1. Login con usuario con plan generado → ir a check-in → completar formulario → confirmar que aparece el ajuste (o "sin cambios") con lenguaje claro.
2. Repetir check-in misma semana → ver estado "ya completado".
3. Marcar "molestia nueva" → confirmar que llama a `/profiles/injuries` (verificar en `GET /profiles/injuries` desde el admin o la app).
### What to check
- `delta_kcal`/`delta_volume` se muestran como porcentaje con signo correcto (negativo = bajada).
- Las etiquetas de las escalas son visibles y no números pelados.
- El disclaimer clínico aparece si el ajuste gobernante es R10 o si se marcan señales digestivas fuera de rango.

## Risks
- Las etiquetas de escalas son provisionales — el socio experto podría invalidarlas; mitigado con el diccionario aislado y comentado.
- El backend no valida rangos server-side en varios campos (`digest_bloating`, `digest_transit`, `rpe`, `performance`) — el formulario debe validar en cliente para no enviar valores fuera de rango.
- `workouts_done` no se precalcula; el usuario podría reportar mal — aceptado, es dato autoinformado por diseño del ticket.
