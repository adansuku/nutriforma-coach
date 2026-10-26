# NUTRI-021: Cerrar el bucle semanal — aplicar el ajuste y generar la semana siguiente

## Story
Como usuario que hace su check-in semanal, quiero que mi plan de la semana
siguiente refleje de verdad el ajuste que el motor de reglas decidió, para
que la promesa "tu plan se adapta cada semana" sea real y no solo un mensaje.

## Goal
Tras un `POST /checkins` con ajuste, existe una semana nueva de
`NutritionPlan`/`TrainingPlan` con el delta aplicado sobre la semana
anterior, generada en background sin que el usuario tenga que pedirlo, y
"Hoy" la carga sin pasos manuales. Cambiar el perfil o una lesión también
regenera sin esperar al check-in.

## Context
Hoy `ProcessCheckin` persiste el `Adjustment` pero nadie lo lee:
`CalorieCalculator#target` siempre calcula desde cero con
`goal_energy_adjustment` fijo por objetivo, y `TrainingPlanBuilder` no recibe
ningún delta de volumen. El contrato de API (`docs/03-api/contrato-api.md`
§6) ya anticipaba esto ("puede desencadenar la regeneración... job async")
pero nunca se implementó. `AdjustmentEngine` siempre elige **una sola regla
gobernante por check-in** (ver `context/gotchas/adjustment-engine-picks-one-rule-not-many.md`);
esto no cambia — lo que falta es consumir ese único ajuste semanal para
construir la semana siguiente.

## Scope
### In scope
- `GenerateNutritionPlan`/`GenerateTrainingPlan` aceptan un ajuste opcional
  y calculan el target de la semana nueva **incrementalmente sobre el plan
  activo anterior** (`target_kcal_nuevo = target_kcal_anterior * (1 +
  delta_kcal_pct)`, acotado por el suelo de `CalorieCalculator#min_calories`;
  volumen de sesiones ajustado por `delta_volume_pct` de forma análoga). Si
  no hay plan anterior (primera semana), se calcula desde cero como hoy.
- Tras `ProcessCheckin` con éxito: encolar `RegenerateWeeklyPlansJob`
  (Sidekiq/`ActiveJob`) que genera `NutritionPlan`/`TrainingPlan` de la
  semana siguiente. `POST /checkins` devuelve `202`-style info en el mismo
  payload (`regeneration: "queued"`) — no bloquea la respuesta HTTP.
- Regenerar también (mismo job, disparo distinto) cuando: se crea o elimina
  una `Injury` (R11 debe excluir/reincluir ejercicios sin esperar al check-in
  — solo afecta a `TrainingPlan`, no a kcal) y cuando se actualiza el
  `Profile` (cambia el objetivo/equipamiento/días — afecta a ambos planes).
  Acción explícita "Regenerar mi plan" en el perfil de la app, que llama al
  mismo endpoint/job.
- Idempotencia: un `week` ya tiene como máximo un `NutritionPlan` y un
  `TrainingPlan` activos por usuario — reintentar el job o un doble envío de
  check-in no crea una segunda semana duplicada (upsert por `user_id` +
  `week`, no `create!` ciego).
- Mobile: tras `POST /checkins`, la pantalla de resultado (`checkin.tsx`)
  enlaza a "Hoy"; "Hoy" siempre carga el plan activo más reciente (ya lo
  hace vía `GET /nutrition-plans`/`GET /training-plans` — se verifica que
  sigue siendo así tras el job, sin cambios de contrato en ese GET).
- Specs exhaustivas: ajuste aplicado (+kcal, -kcal, +volumen, -volumen),
  suelo de kcal alcanzado, sin ajuste (plan igual a la semana anterior),
  lesión nueva (excluye zona sin esperar check-in), idempotencia (reintento
  del job o segundo check-in de la misma semana no duplica).
- Actualizar `docs/05-reglas/motor-reglas.md` (cómo se aplica el delta
  semana a semana) y `docs/03-api/contrato-api.md` (confirmar el contrato
  ya descrito, documentar la ausencia de cambio en el payload de `POST
  /checkins` más allá de lo ya anticipado).

### Out of scope
- Cambiar los valores del motor (pendientes del socio experto).
- Ajuste adaptativo con IA (MVP 3).
- NUTRI-023 (día real del plan, selector de días) — "semana caducada sin
  check-in" se deja con el comportamiento actual (último plan activo se
  mantiene visible), sin aviso nuevo en este ticket.

## Closed decisions
- **Modelo de acumulación**: incremental sobre el plan activo anterior, no
  una suma histórica de todos los `Adjustment` pasados. Es lo que el motor
  ya hace conceptualmente (una regla gobernante por semana) y lo que el
  frontend de check-in ya calcula en cliente (`checkin.tsx`:
  `afterKcal = beforeKcal * (1 + delta_kcal/100)` usando el plan actual como
  base) — este ticket mueve ese cálculo al backend y lo persiste.
- **Sync vs. job**: `ActiveJob`/Sidekiq, async, tal como ya anticipaba
  `contrato-api.md` §6. Primer uso real de Sidekiq en el proyecto (hasta
  ahora solo el scaffold `ApplicationJob`); Redis ya configurado
  (`config/initializers/sidekiq.rb`).
- **Disparo de regeneración por lesión/perfil**: mismo job, no una acción de
  usuario separada salvo el botón explícito "Regenerar mi plan" que el
  ticket pide en Perfil (llama al mismo endpoint).
- **Idempotencia**: `find_or_initialize_by(user:, week:)` en vez de
  `create!`, para que un reintento de job o un check-in duplicado no genere
  una segunda fila de la misma semana.
- **Sin plan anterior**: la primera semana de un usuario sigue generándose
  desde cero (sin ajuste), como hoy — no hay "incremento" sin una base.

## Expected behavior
- Normal: check-in con R1 (-75 kcal, ejemplo) → la semana nueva tiene
  `target_kcal` = target de la semana anterior menos ~7.5%, acotado por el
  suelo.
- Edge: sin ajuste gobernante (`Adjustment.none`) → la semana nueva repite
  el `target_kcal`/volumen de la anterior sin cambios; lesión nueva declarada
  entre check-ins → el training plan se regenera excluyendo esa zona sin
  esperar al próximo check-in, pero el nutrition plan no se toca.
- Failure: el job falla (excepción) → no deja un plan a medias (transacción
  existente ya cubre esto); el check-in en sí ya quedó guardado
  independientemente del resultado del job (no se revierte el check-in si
  la regeneración falla — son dos pasos separados, el ticket pide
  consistencia del plan, no atomicidad check-in+plan).

## Expected output
Cambios en `backend/app/services/{generate_nutrition_plan,generate_training_plan,process_checkin}.rb`,
nuevo `backend/app/jobs/regenerate_weekly_plans_job.rb`,
`backend/app/controllers/v1/{injuries,profiles}_controller.rb` (encolar tras
create/destroy/update), `mobile/src/app/(app)/checkin.tsx` (enlace a Hoy ya
existente, verificar que sigue funcionando con el plan real nuevo),
`docs/05-reglas/motor-reglas.md`, `docs/03-api/contrato-api.md`.

## Success criteria
- Un check-in con ajuste de +100 kcal produce una semana siguiente con
  +100 kcal objetivo sobre el target anterior (criterio de aceptación del
  ticket, verificado con specs end-to-end contra el seed real).
- Tras el check-in, "Hoy" muestra la semana nueva sin pasos manuales.
- Declarar una lesión regenera el entreno excluyendo esa zona sin esperar
  al check-in.
- Reintentar el job o reenviar el mismo check-in no duplica la semana.
- `bundle exec rspec`, RuboCop, Brakeman en verde.

## Architectural impact
- Affected services: backend, mobile
- Referenced decisions: `goal-phase-separate-tables.md`,
  `taper-volume-cap-over-standalone-rule.md`, `injury-area-closed-selector.md`,
  `clinical-logic-single-source-of-truth.md`
- Requires a new decision?: yes — primer uso de un job real de Sidekiq en el
  proyecto, y el modelo de acumulación incremental (ninguno de los dos
  tiene alternativa documentada hoy).

## Verification without automated tests
### Manual flow
1. `bin/dev` levantado, usuario de demo con un `NutritionPlan`/`TrainingPlan`
   de la semana 1 ya generados.
2. Enviar un check-in que dispare un ajuste (p. ej. adherencia baja, R2) vía
   `POST /v1/checkins`.
3. Esperar a que el job de Sidekiq procese (verificar en los logs/Sidekiq
   Web si está montado) y comprobar `GET /v1/nutrition-plans`/`training-plans`:
   existe la semana 2 con el target ajustado.
4. Declarar una `Injury` nueva (`POST /v1/profiles/injuries`) sin hacer
   check-in: verificar que se genera/regenera el training plan excluyendo
   esa zona.

### What to check
- Logs: el job corre sin excepción; sin warnings de N+1 en la regeneración.
- DB: una sola fila por `user_id`+`week` en `nutrition_plans`/`training_plans`
  tras reintentos.
- API/UI: "Hoy" en mobile muestra el plan de la semana nueva tras refrescar.

## Risks
- Primer job real del proyecto: si Sidekiq no está corriendo en un entorno
  (p. ej. test sin worker), el job debe ejecutarse inline en test
  (`Sidekiq::Testing.inline!` o `perform_enqueued_jobs`) para que las specs
  no dependan de un proceso worker externo.
- Acumulación incremental compuesta semana a semana puede alejarse del BMR
  real del usuario con el tiempo (ningún recálculo periódico desde
  `CalorieCalculator`) — aceptado como comportamiento esperado del motor
  (ajuste relativo, no absoluto); fuera de alcance revisar la deriva a largo
  plazo en este ticket.
- Cambiar `Profile` dispara regeneración de ambos planes: si el perfil
  cambia varias veces rápido, se encolan varios jobs — mitigado por la
  idempotencia (`find_or_initialize_by`), el último job en correr gana.
