# Plan + tasks: NUTRI-012

## Strategy
Replicar el patrón ya existente de `INJURY` (recurso 1–N anidado bajo
`PROFILE`, Pundit, serializer plano) para `GOAL`. `PHASE` sigue el mismo
patrón pero anidado bajo `GOAL` y solo lectura. Migraciones puramente
aditivas primero, luego modelos, policies, serializers, rutas/controladores,
specs, y por último documentación.

## Files to touch
- `backend/config/routes.rb`: anidar `goals` bajo `profile`, `phases`
  (solo `index`/`show`) bajo `goals`.
- `backend/db/schema.rb`: regenerado automáticamente por las migraciones.
- `docs/02-datos/esquema-bd.md`: añadir `GOAL`, `PHASE`; documentar
  `TRAINING_PLAN.phase_id`.
- `docs/03-api/contrato-api.md`: documentar `/profiles/goals` CRUD y
  `/profiles/goals/:goal_id/phases` solo lectura.

## New files
- `backend/db/migrate/<ts>_create_goals.rb`: tabla `goals`.
- `backend/db/migrate/<ts>_create_phases.rb`: tabla `phases`.
- `backend/db/migrate/<ts>_add_phase_id_to_training_plans.rb`: columna
  `phase_id` nullable + FK.
- `backend/app/models/goal.rb`
- `backend/app/models/phase.rb`
- `backend/app/policies/goal_policy.rb`
- `backend/app/policies/phase_policy.rb`
- `backend/app/serializers/goal_serializer.rb`
- `backend/app/serializers/phase_serializer.rb`
- `backend/app/controllers/v1/goals_controller.rb`
- `backend/app/controllers/v1/phases_controller.rb`
- `backend/spec/factories/goals.rb`
- `backend/spec/factories/phases.rb`
- `backend/spec/models/goal_spec.rb`
- `backend/spec/models/phase_spec.rb`
- `backend/spec/policies/goal_policy_spec.rb`
- `backend/spec/requests/v1/goals_spec.rb`
- `backend/spec/requests/v1/phases_spec.rb`

## Safety net
- Reversibility: las 3 migraciones son aditivas (`CREATE TABLE` /
  `ADD COLUMN ... :phase_id, null: true`) — cada una tiene rollback trivial
  (`drop_table`, `remove_column`) sin pérdida de datos existentes.
- What can break: nada en el modelo actual — `phase_id` nace nullable y
  ningún código existente lo referencia todavía. El único riesgo real es
  una migración mal ordenada (FK a `goals`/`phases` antes de que la tabla
  exista).
- Rollback plan: `bin/dev exec web bin/rails db:rollback STEP=3` revierte
  las 3 migraciones de este ticket en orden inverso sin tocar tablas
  preexistentes.

## Characterization tests (or verification)
Antes de tocar código existente (ninguno se modifica salvo
`training_plans` que gana una columna nullable):
- [x] 1. Confirmar que la suite actual pasa en verde antes de empezar —
      `bin/dev exec web bash -c "RAILS_ENV=test bundle exec rspec"` (174
      ejemplos, 0 fallos, baseline conocido).
- [ ] 2. Test de regresión explícito: un `Profile` sin ningún `Goal` sigue
      generando/sirviendo su `TrainingPlan` exactamente igual (se añade
      como parte de la task 12, no antes — no hay comportamiento previo
      que caracterizar porque `Goal`/`Phase` no existen aún).

## Tasks (15–60 min)

### Migraciones
- [x] 1. Migración `create_goals`: tabla `goals` (`id: uuid`,
      `profile_id` FK not null, `event_type` string, `target_date` date,
      `target_metric` string, `starting_level` string, `priority`
      integer, `status` string default `"active"`, timestamps) —
      `backend/db/migrate/20260924075909_create_goals.rb`.
- [x] 2. Migración `create_phases`: tabla `phases` (`id: uuid`, `goal_id`
      FK not null, `phase_type` string, `starts_on` date, `ends_on` date,
      `volume_multiplier` float, `intensity_note` string, `carb_band`
      string, timestamps) — `backend/db/migrate/20260924075910_create_phases.rb`.
- [x] 3. Migración `add_phase_id_to_training_plans`: `add_reference
      :training_plans, :phase, type: :uuid, foreign_key: true, null: true`
      — `backend/db/migrate/20260924075912_add_phase_id_to_training_plans.rb`.
- [x] 4. Ejecutar `bin/dev exec web bin/rails db:migrate` en dev y en test
      (`RAILS_ENV=test bin/rails db:migrate`); confirmar
      `backend/db/schema.rb` actualizado con las 3 tablas/columna.

### Modelos
- [x] 5. `Goal` model: `belongs_to :profile`, `has_many :phases,
      dependent: :destroy`; constantes `EVENT_TYPES`/`STATUSES` (abierto,
      no enum cerrado — el doc de decisión exige soportar cualquier
      deporte desde el día uno) con `validates ... inclusion: { in: ... },
      allow_nil: true` solo para `status`; `validates :target_date,
      presence: true` — `backend/app/models/goal.rb`. Añadir
      `has_many :goals, dependent: :destroy` a `Profile`.
- [x] 6. `Phase` model: `belongs_to :goal`; constante `PHASE_TYPES = %w[base
      build peak taper]`; `validates :phase_type, inclusion: { in:
      PHASE_TYPES }, allow_nil: true` — `backend/app/models/phase.rb`.
      Añadir `belongs_to :phase, optional: true` a `TrainingPlan`.

### Policies (Pundit)
- [x] 7. `GoalPolicy`: `show?`/`update?`/`destroy?` con `owner?`
      (`record.profile.user_id == user.id`); también autoriza
      `PhasesController#index` contra el `Goal` padre. `index?`/`create?`
      de goals se autorizan contra `ProfilePolicy` (record = profile),
      igual que `InjuriesController` — ajustado respecto al plan original
      tras revisar `ProfilePolicy`/`InjuriesController` reales: `record`
      en create/index es el `Profile`, no el `Goal` (que no existe aún) —
      `backend/app/policies/goal_policy.rb`.
- [x] 8. `PhasePolicy`: `show?` con `owner?` comparando
      `record.goal.profile.user_id == user.id` —
      `backend/app/policies/phase_policy.rb`.

### Serializers
- [x] 9. `GoalSerializer`: campos planos (`id`, `profile_id`,
      `event_type`, `target_date`, `target_metric`, `starting_level`,
      `priority`, `status`) — `backend/app/serializers/goal_serializer.rb`.
- [x] 10. `PhaseSerializer`: campos planos (`id`, `goal_id`, `phase_type`,
      `starts_on`, `ends_on`, `volume_multiplier`, `intensity_note`,
      `carb_band`) — `backend/app/serializers/phase_serializer.rb`.

### Controladores y rutas
- [x] 11. `V1::GoalsController` (index/create/update/destroy, patrón
      `InjuriesController`: `authorize`, `current_user.profile`,
      `strong_params`) — `backend/app/controllers/v1/goals_controller.rb`.
      Anidar `resources :goals` bajo `resource :profile` en
      `backend/config/routes.rb`.
- [x] 12. `V1::PhasesController` (index/show, solo lectura, anidado bajo
      `goal_id`) — `backend/app/controllers/v1/phases_controller.rb`.
      Anidar `resources :phases, only: %i[index show]` bajo `goals` en
      `backend/config/routes.rb`.

### Tests
- [x] 13. Factories `goals` y `phases`
      (`backend/spec/factories/goals.rb`,
      `backend/spec/factories/phases.rb`) — patrón `injuries.rb`.
- [x] 14. `backend/spec/models/goal_spec.rb`: validaciones y asociación
      con `profile`/`phases`.
- [x] 15. `backend/spec/models/phase_spec.rb`: validación de
      `phase_type` y asociación con `goal`.
- [x] 16. `backend/spec/policies/goal_policy_spec.rb`: owner vs. no-owner
      (patrón `injury_policy_spec.rb`, ajustado a las acciones reales de
      `GoalPolicy`: `show?`/`update?`/`destroy?`).
- [x] 17. `backend/spec/requests/v1/goals_spec.rb`: CRUD completo +
      caso 422 en `target_date` ausente + **regresión**: perfil sin
      `Goal` sigue sirviendo su `TrainingPlan` sin cambios (reutiliza
      `auth_helpers.rb`). Nota: ruta real es `/v1/training-plans` (con
      guion), no `/v1/training_plans` — ajustado tras verificar
      `bin/rails routes`.
- [x] 18. `backend/spec/requests/v1/phases_spec.rb`: index/show anidado,
      404 si el `Goal` no pertenece al usuario autenticado (no 403: el
      scope `profile.goals.find` no encuentra el goal ajeno, igual que
      `InjuriesController`). Anomalía detectada y corregida:
      `PhasesController#index` llamaba `authorize goal` sin acción
      explícita, y Pundit buscaba `GoalPolicy#index?` (inexistente →
      403 por defecto de `ApplicationPolicy`); cambiado a
      `authorize goal, :show?` ya que `GoalPolicy` solo define
      `show?`/`update?`/`destroy?`.
- [x] 19. Ejecutar suite completa:
      `bin/dev exec web bash -c "RAILS_ENV=test bundle exec rspec"` — debe
      quedar en verde (174 + los nuevos ejemplos). Resultado: 198/198.

### Calidad y documentación
- [x] 20. `bin/dev exec web bundle exec rubocop` y
      `bin/dev exec web bundle exec brakeman -q` en verde. RuboCop: 217
      archivos, 0 ofensas. Brakeman: 0 errores de seguridad nuevos (solo
      el aviso EOL de Rails 8.0.5.1 ya conocido).
- [x] 21. Actualizar `docs/02-datos/esquema-bd.md`: secciones `GOAL` y
      `PHASE` (formato tabla existente), nota sobre `TRAINING_PLAN.phase_id`
      nullable y la relación `PROFILE.goal` (enum permanente) vs. `GOAL`
      (entidad con fecha) para evitar confusión de nombres.
- [x] 22. Actualizar `docs/03-api/contrato-api.md`: endpoints
      `/profiles/goals` (CRUD) y `/profiles/goals/:goal_id/phases`
      (solo lectura), siguiendo el formato de los endpoints de `injuries`
      ya documentados.
