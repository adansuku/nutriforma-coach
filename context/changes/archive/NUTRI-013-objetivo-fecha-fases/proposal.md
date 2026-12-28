# NUTRI-013: Objetivo con fecha — fases y regla de viabilidad

## Story
Como usuario con un `Goal` fechado (p. ej. "10K el 30/08"), quiero que el
sistema reparta las semanas restantes en fases (base/build/peak/taper) y me
avise con claridad si el plazo no da para mi nivel, para no entrenar con un
plan silenciosamente irreal.

## Goal
`Goal` pasa de tabla vacía (NUTRI-012) a tener sus `Phase` calculadas
automáticamente al crearse, más una señal de viabilidad explícita en la
respuesta de la API, y el check-in respeta la fase activa al ajustar volumen.

## Context
NUTRI-012 creó el modelo de datos (`Goal`/`Phase`, estructura únicamente).
Este ticket añade el motor: calcular fases hacia atrás desde `target_date`
(`docs/10-decision-objetivos/coach-semanal-vs-planificador-meta.md`), y una
regla de viabilidad cuando faltan pocas semanas para el nivel del usuario.
El reparto exacto de semanas por fase y los umbrales de viabilidad son
**valores provisionales pendientes de validar por el experto** (mismo patrón
que `Rules::InjuryZoneMap` y el resto de `motor-reglas.md`) — no bloquean la
implementación.

## Scope
### In scope
- `Rules::PhaseDurations` — tabla PROVISIONAL `event_type → { min_weeks,
  base_pct, build_pct, peak_pct, taper_pct }`, con entrada genérica de
  fallback (fail-open) para `event_type` no catalogado — diseño multi-deporte
  desde el inicio (decisión §6.3 del doc de producto).
- `Rules::PhaseAssigner` — PORO puro bajo `app/domain/rules/`, calcula fechas
  de inicio/fin y `volume_multiplier`/`intensity_note`/`carb_band` de cada
  `Phase` hacia atrás desde `Goal#target_date`, usando `Rules::PhaseDurations`.
- `Rules::ViabilityCheck` — PORO puro: compara semanas disponibles
  (`today..target_date`) contra `min_weeks` del `event_type`; devuelve
  `ok` o `warning` + mensaje. Nunca bloquea la creación del `Goal`.
- `Services::AssignPhases` — orquesta: `PhaseAssigner` + `ViabilityCheck`,
  persiste los `Phase` (mismo patrón transaccional que `ProcessCheckin`).
  Invocado síncronamente en `GoalsController#create` tras guardar el `Goal`.
- `GoalSerializer` gana un bloque `viability` (`status`, `message`,
  `min_weeks_required`, `weeks_available`) — computado, no persistido.
- `Rules::CheckinContext` gana `current_phase` (vía el factory compartido de
  `data-define-shared-factory-for-defaults.md`), poblado desde el `Goal`
  activo del perfil si existe.
- Nueva regla de check-in (siguiente código libre tras R11): durante fase
  `taper`, suprime cualquier ajuste que incremente volumen.
- Cobertura RSpec exhaustiva: specs unitarios de los 3 POROs nuevos + request
  spec de creación de `Goal` verificando el bloque `viability` y los `Phase`
  creados.

### Out of scope
- Nutrición por fase (carb-load en semana de carrera, no bajar calorías en
  taper) — mencionado en el doc de producto como consecuencia, pero no forma
  parte de los criterios de aceptación de este ticket; follow-up.
- IA generando o ajustando planes — el doc de producto es explícito: reglas
  validadas por el experto, IA solo dentro de esas reglas (MVP 3).
- Edición manual de `Phase` individuales vía API — siguen siendo solo
  lectura, igual que NUTRI-012 las dejó.
- Validación final de los umbrales/reparto por el socio experto — se
  implementa con defaults provisionales citados, igual que R11/InjuryZoneMap.

## Closed decisions
- Viabilidad: calculada al vuelo en el serializer, no persistida — evita
  migración nueva y mantiene la disciplina aditiva de NUTRI-012.
- Asignación de fases: síncrona en `Goal#create`, no bajo demanda ni endpoint
  separado — `GET .../phases` siempre no vacío tras crear el `Goal`.
- Tabla de duraciones por deporte: PROVISIONAL, fail-open con fallback
  genérico — ver `Rules::InjuryZoneMap` como precedente directo.
- Alcance de "el check-in respeta la fase": una única regla nueva que
  bloquea subir volumen en `taper`; no se construye el motor de nutrición
  por fase completo en este ticket.

## Expected behavior
- Normal: `POST /v1/profiles/goals` con `target_date` futura crea el `Goal`,
  calcula y persiste sus `Phase` (base→build→peak→taper) hacia atrás desde
  `target_date`, y la respuesta incluye `viability.status: "ok"`.
- Edge cases:
  - Plazo insuficiente para el `event_type`/nivel → `viability.status:
    "warning"` con mensaje claro; el `Goal` y sus `Phase` se crean igual
    (comprimidas), nunca se bloquea la creación ni se devuelve un plan
    silenciosamente irreal.
  - `event_type` no catalogado en `Rules::PhaseDurations` → usa la entrada
    de fallback genérica (fail-open), no un error.
  - `target_date` ya pasada o igual a hoy → 422 (igual que la validación de
    presencia existente en `Goal`, ampliada a fecha futura).
- Failure: fallo al persistir las `Phase` revierte la creación del `Goal`
  (transacción única en `AssignPhases`), igual que `ProcessCheckin`.

## Expected output
`Goal` creado con sus `Phase` ya pobladas; respuesta de
`POST /v1/profiles/goals` incluye el `Goal` serializado + bloque `viability`.
Durante un check-in con fase `taper` activa, un ajuste que subiría volumen
queda suprimido (motivo visible en `Adjustment#notes`).

## Success criteria
- Dado un objetivo con fecha, se generan `Phase` hasta esa fecha (AC ticket).
- Un plazo insuficiente produce un aviso claro, nunca un plan silenciosamente
  irreal (AC ticket) — cubierto por `viability.status: "warning"`.
- El ajuste del check-in respeta la fase (AC ticket) — cubierto por la nueva
  regla de taper.
- Cobertura RSpec en los 3 POROs nuevos + request spec de creación.

## Architectural impact
- Affected services: backend
- Referenced decisions: `goal-phase-separate-tables.md`,
  `data-define-shared-factory-for-defaults.md`, `injury-area-closed-selector.md`
- Requires a new decision?: no — sigue el patrón ya documentado de valores
  provisionales pendientes de validar por el experto.

## Verification without automated tests
### Manual flow
1. `bin/dev exec web bin/rails db:migrate` (no hay migraciones nuevas
   esperadas; confirmar que no las introduce el build).
2. `POST /v1/profiles/goals` con `target_date` a 20 semanas vista → confirmar
   `viability.status: "ok"` y 4 `Phase` devueltas por
   `GET /v1/profiles/goals/{id}/phases`.
3. Repetir con `target_date` a 3 semanas vista → confirmar
   `viability.status: "warning"` con mensaje, y que el `Goal` se creó igual.
4. Enviar un check-in con el perfil en fase `taper` simulando un ajuste que
   subiría volumen → confirmar que `Adjustment` no sube volumen y las notas
   explican la razón.

### What to check
- Logs: ninguno nuevo esperado (sin jobs async en este ticket).
- DB: `phases` filas creadas con `starts_on`/`ends_on` consistentes y sin
  huecos ni solapes dentro de un mismo `Goal`.
- API/UI: bloque `viability` presente en toda respuesta de `Goal`.

## Risks
- Umbrales/reparto de fases provisionales pueden no sobrevivir a la
  validación del experto → mitigado por diseño PROVISIONAL + fail-open,
  mismo patrón ya aceptado en `InjuryZoneMap`.
- Acoplar la regla de taper al check-in sin tocar nutrición por fase puede
  sentirse incompleto de cara al usuario → aceptado explícitamente como
  fuera de alcance; documentar en el backlog como follow-up si se necesita.
