# Plan + tasks: NUTRI-002

## Strategy
De dentro hacia fuera: primero extender los tipos puros del motor (`Adjustment`,
`CheckinContext`) con los campos nuevos (no rompen R1-R10 con default `[]`),
luego el diccionario zona→muscle_group y `RuleR11` con sus specs aisladas,
después el cableado (`ProcessCheckin` puebla el contexto, `GenerateTrainingPlan`
selecciona `muscle_group` y propaga la exclusión), y por último
`TrainingPlanBuilder` aplicando el filtro. Verificación end-to-end real al
final (Injury real → plan generado sin esos ejercicios), siguiendo el patrón
de NUTRI-007 (specs de servicio contra datos reales, no solo mocks).

## Files to touch
- `app/domain/rules/adjustment.rb`: añadir `excluded_muscle_groups` (array, `[]` default) al `Data.define` y a `Adjustment.none`.
- `app/domain/rules/checkin_context.rb`: añadir `injured_muscle_groups` (array) al `Data.define`.
- `app/domain/rules/adjustment_engine.rb`: registrar `RuleR11` primero en `RULES`; arreglar el comentario "R1-R11" para que sea correcto de verdad.
- `app/services/process_checkin.rb`: `build_context` puebla `injured_muscle_groups` desde `@user.profile.injuries`.
- `app/services/generate_training_plan.rb`: `exercise_candidates` añade `muscle_group` al `select`; se calcula `excluded_muscle_groups` (misma fuente que R11: `Injury` del perfil vía el mapa) y se pasa a `TrainingPlanBuilder.new`.
- `app/domain/rules/training_plan_builder.rb`: `suitable?` excluye por `muscle_group`; constructor acepta `excluded_muscle_groups:`.
- `config/locales/es.yml`: clave `rules.adjustments.r11`.
- `spec/domain/rules/adjustment_engine_spec.rb`: casos nuevos (R11 dispara, R11 gana sobre R7/R8, coexiste con ajuste calórico).
- `spec/domain/rules/plan_builders_spec.rb`: casos de exclusión por `muscle_group` en `TrainingPlanBuilder`.

## New files
- `app/domain/rules/checkin_rules/rule_r11.rb`: la regla, patrón `Base` (como R7/R10).
- `app/domain/rules/injury_zone_map.rb` (o nombre similar): diccionario provisional `area → [muscle_groups]`, comentado como PROVISIONAL. Valores reales de `muscle_group` a mapear: `arms, back, chest, core, full_body, legs, shoulders` (confirmados en el catálogo sembrado por NUTRI-007).
- `spec/domain/rules/checkin_rules/rule_r11_spec.rb`: spec aislado de la regla (primero de su tipo en el repo — no hay precedente de spec por-regla individual, solo `adjustment_engine_spec.rb`).
- `spec/domain/rules/injury_zone_map_spec.rb`: spec del diccionario (mapeo conocido, zona no mapeada → `[]`, normalización básica case-insensitive).
- `spec/services/generate_training_plan_injury_spec.rb`: spec end-to-end (Injury real + catálogo real sembrado, sin mocks) — mismo patrón que `generate_training_plan_seed_spec.rb` de NUTRI-007.

## Safety net
- Reversibility: todo aditivo (campos nuevos con default `[]`, regla nueva, mapa nuevo); revertible con el commit.
- What can break: los tests existentes de R1-R10 y de `TrainingPlanBuilder` si el default `[]`/`excluded_muscle_groups: nil` no es realmente transparente — mitigado ejecutando la suite completa tras cada cambio a un tipo compartido (`Adjustment`, `CheckinContext`).
- Rollback plan: revertir el commit; nada persiste en BD fuera de `Injury` (ya existente, sin cambios de schema en este ticket).

## Characterization tests (or verification)
Antes de tocar `Adjustment`/`CheckinContext`:
- [ ] Confirmar que `bundle exec rspec spec/domain/rules/adjustment_engine_spec.rb spec/domain/rules/plan_builders_spec.rb` pasa en verde (baseline) antes de ampliar los tipos.

## Tasks (15–60 min)
- [ ] 1. Baseline: ejecutar la suite de specs de `rules` existente y confirmar verde antes de tocar nada — `spec/domain/rules/`
- [x] 2. `app/domain/rules/adjustment.rb`: añadir `excluded_muscle_groups` al `Data.define` (default `[]` vía `Adjustment.none` y revisar que `AdjustmentEngine#cap` — que usa `.with(delta_kcal_pct:)` — no necesite tocarse ya que `.with` preserva el resto de campos) — app/domain/rules/adjustment.rb
      → `.with` confirmado transparente (no toca campos no especificados).
- [x] 3. Actualizar las 10 reglas existentes (R1-R10) para incluir `excluded_muscle_groups: []` en su `Adjustment.new` — o confirmar que `Data.define` con default en la definición basta y no hace falta tocarlas una a una (verificar con Ruby: `Data.define` no soporta valores por defecto nativos: si no los soporta, SÍ hay que tocar las 10 reglas o usar un factory method) — app/domain/rules/checkin_rules/rule_r{1..10}.rb (o confirmar que no hace falta)
      → Confirmado: `Data.define` NO soporta defaults (`ArgumentError: missing keyword`).
      Añadido `Base#build_adjustment` (default `excluded_muscle_groups: []`) y las
      10 reglas migradas de `Adjustment.new` a `build_adjustment` — 1 línea por
      regla, sin duplicar el default. 17/17 specs de rules siguen verdes.
- [x] 4. `app/domain/rules/checkin_context.rb`: añadir `injured_muscle_groups` al `Data.define`; actualizar el `context(overrides = {})` helper de `adjustment_engine_spec.rb` con un default (`[]`) para no romper los tests existentes — app/domain/rules/checkin_context.rb, spec/domain/rules/adjustment_engine_spec.rb
      → 17/17 specs de rules verdes.
- [x] 5. `app/domain/rules/injury_zone_map.rb`: diccionario provisional `area → [muscle_groups]` cubriendo zonas comunes (rodilla→legs, hombro→shoulders+arms, lumbar→back+core, tobillo→legs, muñeca→arms, cadera→legs+core), normalización case-insensitive/trim, zona no mapeada → `[]`. Comentario explícito PROVISIONAL — app/domain/rules/injury_zone_map.rb
      → 10 zonas mapeadas; normalización con NFKD para quitar acentos.
- [x] 6. `spec/domain/rules/injury_zone_map_spec.rb`: tests del mapeo — zonas conocidas, zona desconocida → `[]`, mayúsculas/espacios — spec/domain/rules/injury_zone_map_spec.rb
      → 10/10 pasan, incluye normalización de acentos, nil y for_areas (unión+dedup).
- [x] 7. `app/domain/rules/checkin_rules/rule_r11.rb`: `self.priority` menor que R7 (ej. `1`); `applies?` → `ctx.injured_muscle_groups.present?`; `adjustment` → `Adjustment.new(rule: "R11", delta_kcal_pct: 0.0, delta_volume_pct: 0.0, excluded_muscle_groups: ctx.injured_muscle_groups, notes_key: "rules.adjustments.r11")` — app/domain/rules/checkin_rules/rule_r11.rb
      → `priority = 1` (menor que R7=11).
- [x] 8. `spec/domain/rules/checkin_rules/rule_r11_spec.rb`: spec aislado — dispara con `injured_muscle_groups` presente, no dispara si vacío, `excluded_muscle_groups` del adjustment coincide con el del contexto — spec/domain/rules/checkin_rules/rule_r11_spec.rb
      → 4/4 pasan, incluye assert de prioridad vs R7/R8.
- [x] 9. `app/domain/rules/adjustment_engine.rb`: insertar `CheckinRules::RuleR11` primero en `RULES`; corregir el comentario de cabecera para que sea preciso (ya no "R1-R11" implícito sin implementar, sino reflejar el estado real) — app/domain/rules/adjustment_engine.rb
- [x] 10. `config/locales/es.yml`: clave `r11` bajo `rules.adjustments`, mensaje explicando la exclusión y avisando de derivación si persiste (mismo tono que r1-r10) — config/locales/es.yml
- [x] 11. `spec/domain/rules/adjustment_engine_spec.rb`: casos nuevos — "R11 fires when there are injured muscle groups", "prioritizes safety (R11) over recovery (R7)" y sobre R8, "R11 coexists with a calorie rule (R1) at the same time" — spec/domain/rules/adjustment_engine_spec.rb
      → 14/14 pasan (4 nuevos + 10 existentes).
- [x] 12. Ejecutar `spec/domain/rules/adjustment_engine_spec.rb` completo (existentes + nuevos) — confirmar verde antes de seguir con el cableado de servicios
      → 45/45 en toda spec/domain/rules/.
- [x] 13. `app/services/process_checkin.rb`: `build_context` calcula `injured_muscle_groups` a partir de `@user.profile&.injuries&.pluck(:area)` mapeado vía `InjuryZoneMap`, aplanado y sin duplicados; pasarlo al `Rules::CheckinContext.new(...)` — app/services/process_checkin.rb
- [x] 14. `app/services/generate_training_plan.rb`: `exercise_candidates` añade `:muscle_group` al `select`; nuevo método privado que calcula `excluded_muscle_groups` (misma lógica que el paso 13, reutilizable — valorar extraer a un método de clase en `InjuryZoneMap` tipo `InjuryZoneMap.exclusions_for(profile)` para no duplicar la lógica de mapeo+aplanado en dos servicios); pasar a `Rules::TrainingPlanBuilder.new(athlete, exercise_candidates, excluded_muscle_groups:, config:)` — app/services/generate_training_plan.rb, posible ajuste a app/domain/rules/injury_zone_map.rb
      → `InjuryZoneMap.for_areas` ya era suficientemente reutilizable, sin
      necesidad de extraer un método nuevo — usado igual en ambos servicios.
- [x] 15. `app/domain/rules/training_plan_builder.rb`: constructor acepta `excluded_muscle_groups: []`; `suitable?` añade `!excluded_muscle_groups.include?(exercise.muscle_group)`; actualizar el comentario de cabecera del contrato del candidato para incluir `muscle_group` — app/domain/rules/training_plan_builder.rb
- [x] 16. `spec/domain/rules/plan_builders_spec.rb`: casos nuevos de `TrainingPlanBuilder` con `excluded_muscle_groups` — un ejercicio de la zona excluida no aparece, ejercicios de otras zonas sí — spec/domain/rules/plan_builders_spec.rb
      → `ExerciseStub` necesitó el campo `muscle_group` (rompía 4 tests existentes
      hasta añadirlo). 48/48 en spec/domain/rules/ tras el fix + 3 casos nuevos.
- [x] 17. `spec/services/generate_training_plan_injury_spec.rb`: spec end-to-end contra el catálogo real sembrado (NUTRI-007) — crear un usuario+profile+Injury real (`area: "rodilla"` o similar mapeada), generar el plan, confirmar que ningún `session_exercise` tiene `exercise.muscle_group == "legs"` — spec/services/generate_training_plan_injury_spec.rb
      → 3/3 pasan: excluye legs con lesión de rodilla, sigue generando plan
      con otros grupos musculares, y sin lesión sí incluye legs (control negativo).
- [x] 18. Verificación completa: `bundle exec rspec` (suite entera del backend) + RuboCop + Brakeman — confirmar verde, nada roto en R1-R10 ni en specs de `training_plans`/`checkins` existentes
      → 117/117 tests, RuboCop 173 ficheros sin ofensas, Brakeman 0 warnings.

## Review round 1 — fix aplicado
Blocker encontrado por `/nova-review`: el criterio de derivación por
persistencia (≥3 semanas, decisión cerrada del proposal) nunca se implementó
— el mensaje de R11 siempre sugería consultar a un profesional desde la
primera semana, sin importar la duración real.

Fix: `CheckinContext` gana `weeks_injury_persisting` (nuevo campo);
`ProcessCheckin#weeks_injury_persisting` lo calcula contando checkins del
usuario desde `injury.created_at` más antigua (derivado en caliente, sin
columna nueva, tal como decía la decisión cerrada). `RuleR11` elige entre
`notes_key: "r11"` o `"r11_persistent"` según el umbral configurable
`checkin.injury_persistence_weeks` (default 3, PROVISIONAL, en
`rules_engine.yml`). Nueva clave `r11_persistent` en `es.yml`.

De paso, aplicada la sugerencia 1 del review (mensaje `r11` reescrito a
futuro — "en tu próximo plan quitaremos..." en vez de "quitamos" — para no
implicar un cambio síncrono que no ocurre hasta la siguiente generación de
plan).

Nuevo spec `spec/services/process_checkin_spec.rb` (primer spec de este
servicio) cubre el mecanismo real de escalada contra la BD (2 checkins
previos + el actual tras la lesión = 3 semanas → mensaje persistente).

Verificado: 123/123 tests (2 corridas consecutivas), RuboCop 174 ficheros sin
ofensas, Brakeman 0 warnings.
