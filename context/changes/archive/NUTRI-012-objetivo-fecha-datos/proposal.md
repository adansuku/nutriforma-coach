# NUTRI-012: Objetivo con fecha — modelo de datos

## Story
Como backend del producto, quiero un modelo de datos que soporte objetivos
con meta y fecha (p. ej. "10K el 30/08 partiendo de X"), para poder construir
sobre él la planificación por fases (NUTRI-013) sin romper el modelo actual
de objetivo permanente sin fecha.

## Goal
Preparar el esquema (tablas, relaciones, API de lectura/escritura básica)
para que un perfil pueda tener un objetivo con fecha y un plan de
entrenamiento pueda asociarse a una fase de ese objetivo, manteniendo el
caso actual ("sin fecha") funcionando exactamente igual.

## Context
`docs/10-decision-objetivos/coach-semanal-vs-planificador-meta.md` ya fija
la dirección de producto: el objetivo con fecha es un superconjunto del
modelo actual, no un reemplazo. Hoy `PROFILE.goal` es un enum permanente y
`TRAINING_PLAN` es puramente semanal, sin noción de fase ni de horizonte.
Este ticket sienta la base de datos para esa dirección, sin implementar
todavía el motor que calcula fases ni la lógica de viabilidad (NUTRI-013).

## Scope
### In scope
- Tabla `GOAL` nueva, 1–N desde `PROFILE`.
- Tabla `PHASE` nueva, FK a `GOAL`, solo estructura (sin motor de cálculo).
- Columna `phase_id` (FK nullable) en `TRAINING_PLAN`.
- Migraciones aditivas y reversibles (CREATE TABLE + ADD COLUMN nullable,
  sin backfill).
- CRUD básico de `GOAL` vía API (`/profiles/:id/goals`), `PHASE` en
  modo solo-lectura anidado.
- Actualizar `docs/02-datos/esquema-bd.md` y `docs/03-api/contrato-api.md`.
- Registrar la decisión en `context/decisions/` (`/write-decision`).
- RSpec: model specs + request specs, incluyendo regresión explícita de
  perfiles sin `GOAL`.

### Out of scope
- Lógica de asignación de fases y viabilidad del objetivo → NUTRI-013.
- Cualquier cambio en `Rules::AdjustmentEngine` o el motor de check-in
  (el acoplamiento fase↔calorías/carbos durante el taper se documenta como
  nota para NUTRI-013, no se implementa aquí).
- UI de la app móvil → ticket posterior.
- Backfill de fase/microciclo para planes ya existentes.

## Closed decisions
- `GOAL` es una tabla separada (no columnas nuevas en `PROFILE`) — el
  objetivo genérico sin fecha sigue siendo el `PROFILE.goal` actual.
- `PHASE` es una tabla separada con FK a `GOAL` (no campos embebidos en
  `TRAINING_PLAN`) — permite que NUTRI-013 reutilice/consulte fases entre
  planes semanales del mismo macrociclo.
- `TRAINING_PLAN.phase_id` es nullable; NULL = comportamiento actual
  ("sin fecha"), sin necesidad de backfill.
- Campos de `GOAL`: `event_type`, `target_date`, `target_metric`,
  `starting_level`, `priority`, `status`.
- Campos de `PHASE`: `phase_type` (enum base/build/peak/taper), `starts_on`,
  `ends_on`, parámetros (`volume_multiplier`, `intensity_note`,
  `carb_band`) — sin lógica que los calcule, NUTRI-013 los rellena.
- El motor de reglas (`Rules::*`) no se toca en este ticket.
- API: CRUD completo de `GOAL`, `PHASE` solo lectura anidada bajo `GOAL`.
- Verificación vía RSpec (model + request specs), no solo smoke test manual.

## Expected behavior
- Normal: un usuario crea un `GOAL` con fecha vía API; puede consultarlo,
  actualizarlo (p. ej. cambiar fecha o meta) y eliminarlo. Un
  `TRAINING_PLAN` puede quedar asociado a una `PHASE` de ese `GOAL` (FK),
  aunque la asignación real de fases no ocurre en este ticket.
- Edge cases: un perfil sin ningún `GOAL` sigue generando y sirviendo planes
  exactamente igual que hoy (`phase_id` queda NULL). Un `GOAL` puede no
  tener ninguna `PHASE` todavía (se crean después, por NUTRI-013).
- Failure: crear un `GOAL` con `target_date` en el pasado o campos
  requeridos ausentes devuelve 422 con validación estándar de Rails
  (sin reglas de viabilidad — eso es NUTRI-013).

## Expected output
Migraciones aplicadas sin tocar datos existentes; modelos `Goal` y `Phase`
con sus asociaciones; endpoints `/profiles/:id/goals` (CRUD) funcionando;
esquema y contrato de API documentados; decisión registrada.

## Success criteria
- Se puede crear un `GOAL` "10K el 30/08" vía API sin afectar perfiles
  existentes (verificado con request specs).
- Perfiles sin `GOAL` generan/consultan planes igual que antes de este
  cambio (test de regresión explícito).
- `docs/02-datos/esquema-bd.md` y `docs/03-api/contrato-api.md` reflejan
  el esquema real tras la migración.
- CI en verde (RuboCop, Brakeman, bundler-audit, RSpec).

## Architectural impact
- Affected services: backend (Rails API + PostgreSQL).
- Referenced decisions: `docs/10-decision-objetivos/coach-semanal-vs-planificador-meta.md`,
  `context/decisions/data-define-shared-factory-for-defaults.md` (no aplica
  directamente — el motor de reglas no se toca — pero queda como
  antecedente para NUTRI-013).
- Requires a new decision?: yes — se registrará vía `/write-decision` en
  `/nova-wrap` (GOAL/PHASE como tablas separadas vs. embebido en PROFILE).

## Verification without automated tests
### Manual flow
1. `bin/dev exec web bin/rails db:migrate` — confirmar que corre sin error
   sobre una BD con datos de seed existentes.
2. `bin/dev exec web bin/rails runner` — crear un `Goal` para un perfil de
   seed y confirmar que el perfil sigue sirviendo su plan actual sin error.
3. Vía `curl`/Postman: `POST /profiles/:id/goals` con un 10K a fecha futura,
   luego `GET` para confirmar que se devuelve correctamente.

### What to check
- Logs: sin excepciones al migrar ni al generar planes de perfiles
  preexistentes sin `GOAL`.
- DB: `training_plans.phase_id` queda NULL en filas preexistentes tras la
  migración (no se reescriben).
- API/UI: respuesta 201/200 del CRUD de `GOAL`, 422 en validaciones
  fallidas.

## Risks
- Migración aditiva mal ordenada (FK antes de que exista la tabla
  referenciada): mitigar con migraciones separadas y `rails db:migrate:status`
  antes de mergear.
- Confusión futura entre `PROFILE.goal` (enum permanente) y `GOAL` (entidad
  con fecha) por nombres parecidos: mitigar documentando explícitamente la
  distinción en `esquema-bd.md`.
