# NUTRI-049: Deportes configurables (trail, boxeo, pádel, fuerza…)

## Story
Como entrenador de cualquier deporte, quiero un catálogo de deportes con sus tipos de sesión y métricas, para planificar boxeo, pádel, Hyrox… sin que el modelo esté atado a trail/running.

## Goal
Tabla `sports` como fuente de verdad de los deportes; `sport` (exercises, profiles) valida contra ella; `GET /v1/sports`; ejercicios de ejemplo por deporte nuevo.

## Scope
### In scope
- Tabla `sports`: `key` (único), `icon` (nombre Ionicons), `session_types` y `metrics` (string[] de vocabulario cerrado), `engine_supported` (bool), `position`, `active`. Nombre y etiquetas vía i18n (`sports.names.<key>`, `sports.session_types.<k>`, `sports.metrics.<k>`, es + en).
- Datos base en `config/sports.yml` → `SportCatalog.sync!` (idempotente, upsert por `key`), invocado por `catalog:sports` (dentro de `catalog:seed`/`db:seed`) y en `before(:suite)` de RSpec. La migración inserta además las 10 claves + `engine_supported` con SQL (`ON CONFLICT DO NOTHING`) para que la validación funcione tras `db:prepare` sin seed.
- Claves: `trail`, `road` (running, se conserva la clave existente), `strength`, `boxing`, `padel`, `hyrox`, `crossfit`, `cycling`, `swimming`, `general`. `engine_supported`: solo trail, road, strength.
- `Exercise#sport` y `Profile#sport` validan contra `Sport.active` (sin las constantes `SPORTS`). Valores existentes siguen válidos.
- `exercises.metrics` (string[], default `[]`): cómo se prescribe el ejercicio (p. ej. boxeo: `rounds`, `work_seconds`, `rest_seconds`); valida ⊆ métricas del deporte. Nuevo tipo `technique` en `Exercise::TYPES`.
- `GET /v1/sports` (JWT) → lista ordenada por `position`; `GET /v1/exercises` devuelve `metrics`; filtro `?sport=` ya existente.
- Motor: `GenerateTrainingPlan` usa solo ejercicios de deportes `engine_supported`, `general` o sin deporte; perfil con deporte no soportado → `GenerateTrainingPlan::UnsupportedSport` → 422 i18n en `POST /v1/training-plans/generate`; `RegenerateWeeklyPlansJob` omite el entreno (la nutrición sí se regenera).
- Backoffice: select de deporte y chips de filtro desde `sports`; checkboxes de métricas y tipo `technique` en el formulario de ejercicio.
- Seed: 3 ejercicios por deporte nuevo (boxing, padel, hyrox, crossfit, cycling, swimming), publicados, con foto de fallback (`CatalogImagePool`).

### Out of scope
- Metodología experta por deporte (MVP 2); CRUD de deportes en backoffice (se añaden vía yml + seed); cambios en mobile (onboarding sigue con trail/road/strength).

## Closed decisions
- Clave `road` = running (no se crea `running`): no se migran datos.
- Nombres por i18n, no en BD: el catálogo de deportes es vocabulario de producto, no contenido.
- MET para deportes no soportados: fallback `strength` (PROVISIONAL, pendiente socio experto).
- Perfil con deporte no soportado sí se guarda (cliente de un entrenador); solo se bloquea la generación automática de entreno.

## Expected behavior
- Normal: ejercicio boxeo con métricas de rondas y uno de pádel se guardan y `GET /v1/exercises?sport=boxing` devuelve solo el de boxeo con `metrics`.
- Edge: `sport` desconocido → 422 de validación; métrica fuera del deporte → inválido; filtro por deporte inexistente → `[]`.
- Failure: generar entreno con perfil `boxing` → 422 `{ error }`.

## Expected output
`GET /v1/sports` → `[{ key, name, icon, engine_supported, session_types: [{key,name}], metrics: [{key,name}] }]`.

## Success criteria
- Criterios del ticket cubiertos por request specs; RSpec, RuboCop, Brakeman en verde; contrato API y esquema BD actualizados.

## Architectural impact
- Affected services: backend
- Referenced decisions: catalog-images-stock-urls, e2e-specs-against-real-seed, pundit-scope-first-then-authorize
- Requires a new decision?: yes (sports-catalog-table-i18n-names)

## Risks
- Validación contra tabla vacía tras deploy: mitigado con el insert de la migración.
- Ejercicios nuevos de tipo `strength` colándose en planes del motor: mitigado filtrando candidatos por deporte (spec de regresión).
