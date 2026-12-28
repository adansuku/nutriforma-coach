# Plan + tasks: NUTRI-021

## Strategy
Primero el cálculo puro (POROs: cómo se aplica un delta sobre un target/
volumen anterior), después los generadores que lo consumen, luego el job
async y su disparo desde `ProcessCheckin`/injuries/profile, y al final la
verificación en mobile (que ya debería funcionar sin cambios si el contrato
no varía).

## Files to touch
- `app/services/generate_nutrition_plan.rb` — acepta el plan anterior y
  aplica el delta de kcal en vez de recalcular desde `CalorieCalculator`
  cuando hay uno.
- `app/services/generate_training_plan.rb` — acepta el plan anterior y
  aplica el delta de volumen al `TrainingPlanBuilder`.
- `app/domain/rules/training_plan_builder.rb` — acepta
  `volume_delta_pct:` y escala `sets` dentro del rango de la plantilla de
  nivel.
- `app/services/process_checkin.rb` — encola `RegenerateWeeklyPlansJob`
  tras persistir el `Adjustment` (incluso si es `Adjustment.none`, para que
  la semana siguiente exista igualmente).
- `app/controllers/v1/injuries_controller.rb` (`create`/`destroy`),
  `app/controllers/v1/profiles_controller.rb` (`update`) — encolan el mismo
  job tras persistir.
- `config/rules_engine.yml` — ningún valor nuevo requerido (reutiliza
  `max_calorie_adjust_pct`, `weekly_volume_increase_max` ya existentes para
  acotar, si aplica).
- `docs/05-reglas/motor-reglas.md`, `docs/03-api/contrato-api.md` —
  documentar el modelo incremental y confirmar el contrato ya anticipado.
- `mobile/src/app/(app)/checkin.tsx` — verificar que el enlace a "Hoy" tras
  el resultado sigue funcionando contra el plan real nuevo (sin cambios de
  contrato esperados, solo verificación).

## New files
- `app/jobs/regenerate_weekly_plans_job.rb`
- `spec/jobs/regenerate_weekly_plans_job_spec.rb`
- `spec/services/generate_nutrition_plan_adjustment_spec.rb`
- `spec/services/generate_training_plan_adjustment_spec.rb`
- `spec/requests/v1/checkins_regeneration_spec.rb` (o ampliar el request
  spec de checkins existente si lo hay — revisar en tarea 1)
- `context/decisions/incremental-weekly-adjustment.md`
- `context/decisions/first-sidekiq-job.md`

## Safety net
- Reversibility: rama única `feature/NUTRI-021-*`; revert = `git revert` del PR.
- What can break: cualquier spec existente que asuma que
  `GenerateNutritionPlan`/`GenerateTrainingPlan` siempre calculan desde cero
  (`generate_nutrition_plan_seed_spec.rb`, `generate_training_plan_seed_spec.rb`,
  `generate_training_plan_injury_spec.rb`) — deben seguir en verde sin pasar
  un ajuste (comportamiento por defecto sin cambios).
- Rollback plan: los specs de seed/injury existentes corren tras cada tarea
  de los generadores; si algo se rompe, se arregla antes de seguir.

## Characterization tests (or verification)
Antes de modificar código existente:
- [x] Baseline: `bundle exec rspec spec/services/generate_nutrition_plan_seed_spec.rb spec/services/generate_training_plan_seed_spec.rb spec/services/generate_training_plan_injury_spec.rb spec/services/process_checkin_spec.rb` → 11/11 verde.
- [x] Request spec existente: `spec/requests/v1/checkins_spec.rb` (se amplía, no se crea uno nuevo).
- [x] Modo de test de jobs: el proyecto no tenía `queue_adapter` de test
      configurado (`config/application.rb` fija `:sidekiq` para todos los
      entornos, sin override en `test.rb`, sin gema `sidekiq-testing`).
      Añadido `config.active_job.queue_adapter = :test` en
      `config/environments/test.rb` + `config.include ActiveJob::TestHelper`
      en `spec/rails_helper.rb` (built-in de Rails, sin dependencia nueva).
      Verificado: el baseline anterior sigue en verde tras el cambio.

## Tasks (15–60 min)
- [x] 1. Investigar modo de test de jobs disponible en el proyecto —
      resuelto en "Characterization tests" arriba: sin `queue_adapter` de
      test configurado, se añade `config.active_job.queue_adapter = :test`
      + `ActiveJob::TestHelper` (built-in, sin gema nueva).
- [x] 2. `TrainingPlanBuilder#call` acepta `volume_delta_pct: 0.0` y escala `sets` del nivel dentro de `[min, max]` de `strength_by_level` + test unitario (3 ejemplos, verde; no rompe los 5 ejemplos existentes de `generate_training_plan_{seed,injury}_spec.rb`) — `training_plan_builder.rb`, `training_plan_builder_spec.rb` (nuevo)
- [x] 3. `GenerateNutritionPlan` acepta `delta_kcal_pct: 0.0`; busca el plan
      anterior por `week` internamente (no requiere que el caller lo pase);
      si existe, `target_kcal` = `previous.target_kcal * (1 + delta_kcal_pct)`
      vía el nuevo `CalorieCalculator#target_with_delta` (mismo suelo que
      `#target`); sin plan previo, cálculo desde cero sin cambios. `persist`
      pasa de `create!` a `find_or_initialize_by(week:)` para la
      idempotencia que pide la tarea 5 (ya resuelta aquí, no se repite en el
      job) + 5 tests (primera semana, delta +/-, suelo, idempotencia) —
      `generate_nutrition_plan.rb`, `calorie_calculator.rb` (nuevo método
      público `target_with_delta`), `generate_nutrition_plan_adjustment_spec.rb` (nuevo)
- [x] 4. `GenerateTrainingPlan` acepta `delta_volume_pct: 0.0` (sin lookup de
      plan anterior — el builder usa el rango absoluto `[min,max]` del
      nivel, no el valor previo) y lo pasa al builder; `persist` también
      pasa a `find_or_initialize_by(week:)` + 3 tests (deload reduce sets,
      idempotencia, sesiones viejas se reemplazan) —
      `generate_training_plan.rb`, `generate_training_plan_adjustment_spec.rb` (nuevo)
- [x] 5. `RegenerateWeeklyPlansJob`: recibe `user_id` + `reason:` (`"checkin"`
      por defecto, `"injury_changed"`, `"profile_changed"` — decisión no
      prevista en la spec, ver nota abajo). Para `reason: "checkin"` genera
      ambos planes de `checkin.week + 1`, aplicando los deltas del
      `Adjustment` más reciente (o ninguno). Para los otros dos, regenera
      en sitio la semana activa actual sin ajuste. 7 tests (checkin con
      ajuste, primera semana sin check-in, checkin sin ajuste, idempotencia,
      sin perfil, injury_changed, profile_changed), verde.
      **Hallazgo real durante el build**: la primera versión calculaba la
      semana destino con `plans.maximum(:week) + 1` *dentro* del job — esto
      rompe la idempotencia real (un reintento tras la primera ejecución ya
      exitosa avanzaría a la semana+2, no repetiría la semana+1). Corregido:
      la semana destino para `reason: "checkin"` se deriva de
      `checkin.week + 1` (dato estable del evento que disparó el job), no
      del estado mutable de los planes ya generados —
      `app/jobs/regenerate_weekly_plans_job.rb`, `regenerate_weekly_plans_job_spec.rb` (nuevo)
- [x] 6. `ProcessCheckin#call` encola `RegenerateWeeklyPlansJob.perform_later(@user.id)`
      fuera del bloque `ActiveRecord::Base.transaction` (tras el commit) +
      2 tests (se encola tras éxito, no se encola si `create!` falla) —
      `process_checkin.rb`, `process_checkin_spec.rb`
- [x] 7. `InjuriesController#create`/`#destroy` encolan `reason:
      "injury_changed"` solo si ya existe un `TrainingPlan`.
      `ProfilesController#update` encola `reason: "profile_changed"` solo
      si ya existe algún plan (no en `create`, que es la generación inicial
      explícita, distinta de una edición) + 4 request specs nuevos —
      `injuries_controller.rb`, `profiles_controller.rb`,
      `injuries_spec.rb`, `profiles_spec.rb`
- [x] 8. Specs end-to-end contra el seed real + `perform_enqueued_jobs`
      (job realmente ejecutado, no solo encolado): `POST /v1/checkins` real
      → la semana 2 existe con el target esperado (criterio de aceptación
      literal del ticket); `POST /v1/profiles/injuries` real → el training
      plan ya existente se regenera excluyendo la zona sin esperar al
      check-in. 2 ejemplos, verde — `spec/requests/v1/checkins_regeneration_spec.rb` (nuevo)
- [x] 9. `docs/05-reglas/motor-reglas.md` §3: nueva subsección "Aplicación
      semana a semana" documentando el modelo incremental.
      `docs/03-api/contrato-api.md` §6: confirma el contrato ya anticipado
      de `POST /checkins` (job async, sin cambio de payload) y documenta la
      regeneración disparada por injuries/profile.
- [x] 10. Verificación de código (no Expo en vivo — sin cambios de
      contrato que probar visualmente, confirmado leyendo el código real):
      `checkin.tsx` ya enlaza al resultado vía `latestNutritionPlan()`
      (`src/api/plans.ts`), que toma `list[0]` de `GET /nutrition-plans`;
      el controller (`order(week: :desc)`) ya garantiza que `list[0]` es
      la semana más reciente — el flujo funciona sin tocar mobile. Mismo
      patrón confirmado en `GET /training-plans`.
- [x] 11. Verificación final: `bundle exec rspec` completo → 307/307 verde
      (91.83% de cobertura); RuboCop sobre todos los ficheros tocados → sin
      offenses; Brakeman → solo el warning EOL de Rails preexistente, sin
      hallazgos nuevos; sin `TODO`/`FIXME` en el diff.
