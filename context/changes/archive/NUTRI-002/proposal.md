<!-- Keep this spec ≤ 60 lines. Bullets and tables, not prose. It's loaded on every nova-build turn. -->
# NUTRI-002: Regla R11 — lesión/molestia nueva

## Story
Como usuario con una lesión activa, quiero que el plan de entreno no incluya ejercicios que la comprometan, para entrenar con seguridad.

## Goal
`AdjustmentEngine` implementa R11 con máxima prioridad (por encima de R7/R8); un usuario con `Injury` activas obtiene un `TrainingPlan` sin ejercicios de las zonas afectadas.

## Context
El motor solo tiene R1-R10 pese a que el comentario y la doc dicen R1-R11. `Injury` (durable, `area` estructurada, `belongs_to :profile`) ya existe y NUTRI-008 ya la usa desde el check-in móvil (`POST /profiles/injuries`, acción independiente del payload del checkin). `Checkin.discomfort` es texto libre sin uso. `TrainingPlanBuilder`/`GenerateTrainingPlan` no seleccionan `muscle_group` hoy; `Adjustment` no tiene campo para zonas excluidas.

## Scope
### In scope
- `Rules::CheckinRules::RuleR11`, mismo patrón que R7/R10 (`Base`, `self.priority`, `applies?`, `adjustment`). Registrada **primera** en `AdjustmentEngine::RULES`, `priority` menor que R7 (ej. `1`).
- `Rules::CheckinContext` gana un campo `injured_muscle_groups` (array de strings, `[]` por defecto) — `ProcessCheckin#build_context` lo puebla mapeando `user.profile.injuries.pluck(:area)` a través del diccionario provisional.
- Diccionario provisional `area → [muscle_groups]` (backend, ej. `Rules::InjuryZoneMap` o similar), cubriendo zonas comunes (rodilla, hombro, lumbar, tobillo, muñeca, cadera) → valores de `Exercise::MUSCLE_GROUPS` (legs/chest/back/shoulders/arms/core), **comentado explícitamente como PROVISIONAL pendiente de validación del socio experto**.
- `Rules::Adjustment` gana un campo `excluded_muscle_groups` (array, `[]` por defecto en `Adjustment.none` y en el resto de reglas).
- `GenerateTrainingPlan`: añade `muscle_group` al `select` de `exercise_candidates`; lee `excluded_muscle_groups` del `Adjustment` gobernante (vía `ProcessCheckin`/nueva consulta directa a `Injury` — decidir en build según qué sea más simple) y lo pasa a `TrainingPlanBuilder.new(athlete, exercises, excluded_muscle_groups:, config:)`.
- `TrainingPlanBuilder#suitable?` gana una condición: excluir si `exercise.muscle_group` está en `excluded_muscle_groups`.
- Bandera de derivación: si la molestia declarada (misma `Injury.area`, o cualquiera activa) lleva **≥3 semanas consecutivas** con checkins (default provisional, mismo criterio que R10 en la doc — "si persiste 3+ sem → recomendar profesional"), el mensaje de R11 lo indica explícitamente. No se añade columna nueva para esto en el MVP1: se deriva en el momento a partir del historial de `Checkin`s con `Injury` activa, no se persiste como estado aparte.
- i18n: clave `rules.adjustments.r11` en `config/locales/es.yml`, mensaje explicando la exclusión + aviso de derivación si persiste.
- Specs exhaustivas: `spec/domain/rules/checkin_rules/rule_r11_spec.rb` (nuevo, primer spec de regla individual — extraer también uno para R7/R10 como referencia si aporta, opcional) + casos nuevos en `adjustment_engine_spec.rb` (R11 dispara, R11 gana sobre R7/R8, R11 coexiste con un ajuste calórico) + specs de `TrainingPlanBuilder` con exclusión.
- Arreglar el comentario de `AdjustmentEngine` para que dejar de "mentir" sea verificable (ya no dirá R1-R11 sin implementarlo).

### Out of scope
- UI de la app para declarar lesiones (`mobile/`) — eso es NUTRI-006, ya planificado.
- Diagnosticar o dar consejo clínico — línea roja permanente.
- Persistir el estado de "derivación recomendada" como columna/flag propia — se deriva en caliente por ahora.
- Mapa zona→muscle_group validado por el experto — se implementa provisional, sin cerrar el ticket como validado (igual que el resto del motor).

## Closed decisions
- Fuente de la zona: **`Injury` del perfil** (no `Checkin.discomfort`, que queda documentado como sin uso — coincide con `motor-reglas.md §4.2` y con el trabajo ya hecho en NUTRI-008).
- Mapa zona→muscle_group: **diccionario provisional cerrado en código**, marcado como pendiente de validación del experto.
- Propagación de la exclusión: **campo nuevo `excluded_muscle_groups` en `Adjustment`** (no una consulta desacoplada de `Injury` en `GenerateTrainingPlan`) — así R11 "gana prioridad" de forma real en el mecanismo, no solo en el mensaje.
- Persistencia (default provisional): **3 semanas consecutivas** de checkins con la misma lesión activa disparan la bandera de derivación en el mensaje, sin columna nueva.

## Expected behavior
- Normal: usuario sin `Injury` activas → R11 nunca aplica, resto de reglas sin cambios.
- Edge: usuario con `Injury` activa cuya `area` no está en el diccionario provisional → no se excluye nada (fail-open, no falla el checkin), pero el `Adjustment` sigue registrando R11 si aplica alguna zona sí mapeada.
- Edge: R11 y un ajuste calórico (ej. R1) aplican a la vez → coexisten (R11 no es de calorías), respetando el meta-tope de un solo ajuste de kcal.
- Failure: ninguna — R11 nunca debe romper el flujo de generación de plan aunque el mapeo falle; exclusión vacía es un resultado válido.

## Expected output
`RuleR11` registrada y con máxima prioridad; `TrainingPlan` generado sin ejercicios de zonas lesionadas cuando aplica; specs verdes; comentario de `AdjustmentEngine` correcto.

## Success criteria
- Un check-in con `Injury` activa produce un `Adjustment` con `rule: "R11"` y `excluded_muscle_groups` no vacío (si la zona mapea).
- La exclusión se refleja en el siguiente `TrainingPlan` generado.
- R11 gana en prioridad a cualquier otra regla que se dispare a la vez (test explícito vs R7/R8).
- El comentario de `AdjustmentEngine` ya no menciona R1-R11 sin implementarlo.

## Architectural impact
- Affected services: backend.
- Referenced decisions: none.
- Requires a new decision?: no (elecciones cerradas arriba).

## Verification without automated tests
### Manual flow
1. Crear una `Injury` con `area: "rodilla"` para un usuario vía admin/consola.
2. Generar un `TrainingPlan` → confirmar que no aparecen ejercicios con `muscle_group: "legs"`.
3. Hacer un check-in para ese usuario → confirmar `Adjustment.rule == "R11"`.
### What to check
- `RULES` en `AdjustmentEngine` tiene `RuleR11` primero.
- El mensaje de R11 en español, coherente con el resto de `es.yml`.
- Ningún test existente de R1-R10 se rompe por los campos nuevos (`excluded_muscle_groups: []` no interfiere).

## Risks
- El diccionario provisional puede no cubrir todas las `area` reales que los usuarios escriban (texto libre en `Injury.area`) — mitigado con fail-open (zona no mapeada = sin exclusión, no error) y matching case-insensitive/normalizado básico.
- Añadir un campo a `Adjustment`/`CheckinContext` (Data.define) es un cambio dentro del motor puro — bajo riesgo, pero tocar tipos compartidos exige revisar todos los call sites (R1-R10, specs existentes).
