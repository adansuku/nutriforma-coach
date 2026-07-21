# NUTRI-008: Check-in semanal en la app móvil

- **Área:** mobile · **Tipo de rama:** `feature`
- **Prioridad:** 🟠 media (es el bucle central del producto)

## Problema

El check-in semanal es el mecanismo que hace de Nutriforma un *coach* y no un
generador de planes estático: el usuario reporta, el motor ajusta, el plan de la
semana siguiente cambia.

El backend está listo: `GET /v1/checkins/prepare`, `POST /v1/checkins`,
`GET /v1/adjustments`, con `ProcessCheckin` + `AdjustmentEngine` detrás.
En la app existe `src/app/(app)/checkin.tsx` como pantalla, pero sin el flujo real.

## Objetivo

Cerrar el bucle: el usuario hace su check-in semanal en la app y ve qué ha
ajustado el sistema y por qué.

## Alcance

### Dentro
- `mobile/src/api/checkins.ts`: `prepareCheckin()`, `createCheckin()`,
  `listAdjustments()` + tipos derivados del contrato.
- Formulario de check-in con las escalas 1–5 (energía, hambre, digestión…),
  adherencia, peso y señales digestivas (`docs/06-microbiota/`).
- Usar `GET /checkins/prepare` para precargar lo que el backend ya sabe.
- Pantalla de resultado: **qué se ha ajustado y por qué**, en lenguaje claro.
- Declarar molestia/lesión nueva → alimenta R11 (coordinar con NUTRI-002).
- Estado "ya hiciste el check-in esta semana".
- Tests (requiere NUTRI-003).

### Fuera
- Recordatorios push — ticket aparte.

## Decisiones abiertas
- **La semántica de las escalas 1–5 está pendiente del socio experto**
  (`docs/05-reglas/motor-reglas.md §5.5`: *"qué significa energía 2"*). La UI
  debe mostrar etiquetas, no números pelados — y esas etiquetas dependen de esa
  validación. Se puede maquetar con provisionales marcados como tales.

## Criterios de aceptación
- Un usuario con plan puede completar el check-in y recibir un `Adjustment`.
- El resultado explica el ajuste en lenguaje natural (i18n, `es` por defecto).
- El plan de la semana siguiente refleja el ajuste.

## Notas
- ⚠️ Leer https://docs.expo.dev/versions/v57.0.0/ antes de escribir código
  (`mobile/AGENTS.md`).
