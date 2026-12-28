# Plan + tasks: NUTRI-005

## Strategy
De dentro hacia fuera: primero `ApplicationPolicy` + el manejo de Pundit en
`Backoffice::BaseController` (infraestructura), luego las políticas por
recurso con sus specs aisladas, después `authorize`/`verify_authorized` en
los controladores v1 (uno o dos por tarea, ejecutando la suite tras cada
uno para detectar cualquier acción olvidada de inmediato), luego el
`AdminPolicy` con la restricción de `subscription`, y por último los specs
de request de denegación cross-user con dos usuarios nombrados. Verificación
completa al final.

## Files to touch
- `app/controllers/application_controller.rb`: sin cambios de contrato (ya
  tiene `Pundit::Authorization` + `rescue_from`), pero confirmar que sigue
  siendo la base correcta.
- `app/controllers/backoffice/base_controller.rb`: añadir `include
  Pundit::Authorization` + `rescue_from Pundit::NotAuthorizedError` (redirect
  + flash, no JSON).
- `app/controllers/v1/checkins_controller.rb`, `injuries_controller.rb`,
  `measurements_controller.rb`, `session_exercises_controller.rb`,
  `meals_controller.rb`, `substitutions_controller.rb`,
  `adjustments_controller.rb`, `training_plans_controller.rb`,
  `nutrition_plans_controller.rb`, `profiles_controller.rb`: añadir
  `authorize record` tras el scope manual existente (no lo sustituye);
  `after_action :verify_authorized`.
- `app/controllers/backoffice/users_controller.rb`: `authorize @user,
  :subscription?` en la acción `subscription`.
- `config/locales/es.yml`: confirmar que `errors.not_authorized` sirve tal
  cual para el flash del backoffice (ya existe, usado hoy en JSON).

## New files
- `app/policies/application_policy.rb`: patrón estándar Pundit (`user`,
  `record`, `Scope`).
- `app/policies/profile_policy.rb`, `injury_policy.rb`, `checkin_policy.rb`,
  `measurement_policy.rb`, `training_plan_policy.rb`,
  `nutrition_plan_policy.rb`, `substitution_policy.rb`, `adjustment_policy.rb`,
  `session_exercise_policy.rb`, `meal_policy.rb`: todas con la misma regla
  base — `record` pertenece a `user` (vía `user_id` directo o a través de
  `profile`/`checkin`/`training_plan`/`nutrition_plan` según el recurso).
- `app/policies/admin_policy.rb`: `subscription?` → `user.superadmin?` (aquí
  `user` es el `Admin` autenticado — Pundit usa ese nombre de parámetro
  aunque el modelo sea `Admin`, no `User`).
- `spec/policies/*_spec.rb`: uno por política nueva (patrón `permit`/`forbid`
  con dos usuarios).
- `spec/requests/v1/injuries_spec.rb`: no existe hoy — crearlo (cubre
  también el caso base, no solo denegación).

## Safety net
- Reversibility: todo aditivo (políticas nuevas, `authorize` añadido sobre
  scopes existentes); revertible con el commit.
- What can break: `verify_authorized` puede romper una acción si me olvido
  de llamar `authorize` en algún método — mitigado ejecutando la suite
  completa tras cada controlador tocado (debe fallar ruidosamente ahí, no
  después).
- Rollback plan: revertir el commit; ningún cambio de schema.

## Characterization tests (or verification)
Antes de tocar cualquier controlador:
- [ ] Confirmar el comportamiento actual: `bundle exec rspec spec/requests/`
      completo pasa en verde (baseline), incluido el único test cross-user
      existente (`substitutions_spec.rb`, espera 404) — no debe cambiar.

## Tasks (15–60 min)
- [x] 1. Baseline: ejecutar `spec/requests/` completo y confirmar verde
      antes de tocar nada.
      → 46/46 verde.
- [x] 2. `app/policies/application_policy.rb`: patrón estándar Pundit
      (`initialize(user, record)`, predicados por defecto `false`, clase
      `Scope` base) — app/policies/application_policy.rb
- [x] 3. `app/controllers/backoffice/base_controller.rb`: `include
      Pundit::Authorization`; `rescue_from Pundit::NotAuthorizedError` con
      `redirect_to` + `flash[:alert] = I18n.t("errors.not_authorized")` (no
      romper el flujo de `require_admin!` existente) —
      app/controllers/backoffice/base_controller.rb
      → añadido `pundit_user` override (apunta a `current_admin`, no
      `current_user`, que no existe en este stack).
- [x] 4. Verificar que el paso 3 no rompe ningún spec de backoffice
      existente: `bundle exec rspec spec/requests/backoffice/`
      → 11/11 verde.
- [x] 5. `app/policies/profile_policy.rb` + `injury_policy.rb`: regla
      `record.user_id == user.id` (profile) / `record.profile.user_id ==
      user.id` (injury, vía `belongs_to :profile`) —
      app/policies/profile_policy.rb, app/policies/injury_policy.rb
- [x] 6. `spec/policies/profile_policy_spec.rb` +
      `spec/policies/injury_policy_spec.rb`: dos usuarios nombrados
      (`owner`/`other`), assertions directas sobre el objeto de policy (sin
      pundit-matchers, no estaba en el Gemfile — no se añade dependencia
      nueva sin que estuviera en el spec) — 12/12 pasan.
      spec/policies/profile_policy_spec.rb, spec/policies/injury_policy_spec.rb
- [x] 7. `app/controllers/v1/profiles_controller.rb`: `authorize
      current_profile` en `show`/`update` (tras el scope manual existente);
      `after_action :verify_authorized` — app/controllers/v1/profiles_controller.rb
      → también `create` (authorize sobre el profile recién construido).
- [x] 8. `app/controllers/v1/injuries_controller.rb`: `authorize profile`
      (o el recurso injury según corresponda) en las 3 acciones;
      `after_action :verify_authorized` —
      app/controllers/v1/injuries_controller.rb
      → `index`/`create` autorizan el `profile` vía `ProfilePolicy`
      (`:show?`/`:update?` explícitos, ya que `InjuryPolicy` no aplica a un
      `Profile` y no hay una `injury` individual en esas acciones);
      `destroy` autoriza la `injury` concreta con `InjuryPolicy`.
- [x] 9. Ejecutar `spec/requests/v1/profiles_spec.rb` — confirmar verde
      (ningún cambio de código de estado)
      → 8/8 verde.
- [x] 10. `spec/requests/v1/injuries_spec.rb` (nuevo, no existía): casos
      base (index/create/destroy del propio usuario) + caso denegado con
      `user_a`/`user_b` nombrados — spec/requests/v1/injuries_spec.rb
      → 5/5 pasan.
- [x] 11. `app/policies/checkin_policy.rb` + `measurement_policy.rb`: regla
      `record.user_id == user.id` — app/policies/checkin_policy.rb,
      app/policies/measurement_policy.rb
      → `CheckinPolicy` opera sobre el `User` mismo como `record` (no hay
      un `Checkin` individual en index/create — ver decisión en tarea 13).
- [x] 12. `spec/policies/checkin_policy_spec.rb` +
      `spec/policies/measurement_policy_spec.rb` —
      spec/policies/checkin_policy_spec.rb, spec/policies/measurement_policy_spec.rb
      → 6/6 pasan.
- [x] 13. `app/controllers/v1/checkins_controller.rb`: `authorize
      current_user, :index?` en `index` (no hay un `record` individual que
      autorizar en `create`/`prepare` — documentar por qué esas dos
      acciones no llevan `authorize` explícito, o decidir el enfoque
      correcto al implementar); `app/controllers/v1/measurements_controller.rb`:
      `authorize current_user, :index?` en `index`, `authorize measurement`
      tras crear en `create` —
      app/controllers/v1/checkins_controller.rb,
      app/controllers/v1/measurements_controller.rb
      → Decisión: `CheckinPolicy`/`MeasurementPolicy#index?` autorizan sobre
      `current_user` mismo como `record` (trivialmente true, pero activa
      `verify_authorized` como red de seguridad); `create` de measurements
      cambiado a `build` + `authorize` + `save!` para tener un record real
      que autorizar antes de persistir.
- [x] 14. Ejecutar `spec/requests/v1/checkins_spec.rb` — confirmar verde
      → 7/7 pasan.
- [x] 15. `spec/requests/v1/measurements_spec.rb`: añadir caso denegado
      cross-user con `user_a`/`user_b` nombrados (si el spec ya existe,
      ampliarlo; si no, verificar dónde vive) — no existía, creado desde
      cero. Bug propio detectado y arreglado: `authorize current_user,
      :index?` sin `policy_class:` infería `UserPolicy` (inexistente) —
      spec/requests/v1/measurements_spec.rb
- [x] 16. `app/policies/training_plan_policy.rb` + `nutrition_plan_policy.rb`
      + `session_exercise_policy.rb` + `meal_policy.rb`: regla
      `record.user_id == user.id` (plans) / a través de la relación
      `session→training_plan` y `nutrition_plan` respectivamente —
      app/policies/training_plan_policy.rb,
      app/policies/nutrition_plan_policy.rb,
      app/policies/session_exercise_policy.rb, app/policies/meal_policy.rb
- [x] 17. Specs de esas 4 políticas — 16/16 pasan.
      spec/policies/training_plan_policy_spec.rb,
      spec/policies/nutrition_plan_policy_spec.rb,
      spec/policies/session_exercise_policy_spec.rb,
      spec/policies/meal_policy_spec.rb
- [x] 18. `app/controllers/v1/training_plans_controller.rb` +
      `nutrition_plans_controller.rb`: `authorize plan` en `show` (tras el
      scope manual); `authorize current_user, :generate?` en `generate`;
      `after_action :verify_authorized` —
      app/controllers/v1/training_plans_controller.rb,
      app/controllers/v1/nutrition_plans_controller.rb
- [x] 19. `app/controllers/v1/session_exercises_controller.rb` +
      `meals_controller.rb`: `authorize record` tras `owned_session_exercise`/
      `owned_meal` (mantener el scope manual); `after_action
      :verify_authorized` — app/controllers/v1/session_exercises_controller.rb,
      app/controllers/v1/meals_controller.rb
- [x] 20. Ejecutar `spec/requests/v1/plans_spec.rb` +
      `spec/requests/v1/substitutions_spec.rb` — confirmar que
      substitutions_spec sigue esperando 404 (no cambia)
      → 6/6 verde; confirmado explícitamente que sigue en 404, sin cambio
      de comportamiento observable.
- [x] 21. `spec/requests/v1/session_exercises_spec.rb` (o donde viva el
      test de substitute) y `spec/requests/v1/meals_spec.rb`: caso denegado
      con `user_a`/`user_b` nombrados (ampliar el patrón existente de
      `substitutions_spec.rb` con nombres explícitos en vez de "other")
      → no existían ficheros separados; ambos endpoints (session-exercises
      y meals) viven en substitutions_spec.rb — ampliado ahí con casos
      "user_a substituting user_b's X" + añadido el caso base de meals que
      faltaba. 6/6 pasan.
- [x] 22. `app/policies/substitution_policy.rb` + `adjustment_policy.rb`:
      regla `record.user_id == user.id` (substitution) / vía `checkin` para
      adjustment; `app/controllers/v1/substitutions_controller.rb` +
      `adjustments_controller.rb`: `authorize current_user, :index?`;
      `after_action :verify_authorized` —
      app/policies/substitution_policy.rb, app/policies/adjustment_policy.rb,
      app/controllers/v1/substitutions_controller.rb,
      app/controllers/v1/adjustments_controller.rb
      → mismo patrón que CheckinPolicy (record = current_user), con
      policy_class: explícito para evitar el bug de UserPolicy inferido.
- [x] 23. Ejecutar toda `spec/requests/v1/` — confirmar verde
      → 44/44 verde.
- [x] 24. `app/policies/admin_policy.rb`: `subscription?` →
      `user.superadmin?` (donde `user` es el `Admin` autenticado, nombre de
      parámetro estándar de Pundit) — app/policies/admin_policy.rb
- [x] 25. `spec/policies/admin_policy_spec.rb`: `permit` para `superadmin`,
      `forbid` para `operator` en `subscription?` —
      spec/policies/admin_policy_spec.rb → 2/2 pasan. Creada
      `spec/factories/admins.rb` (no existía; specs previos usaban
      `Admin.create!` directo).
- [x] 26. `app/controllers/backoffice/users_controller.rb`: `authorize
      @user, :subscription?` en la acción `subscription` (el registro
      autorizado es el `User`, pero la política consulta `admin.superadmin?`
      — confirmar cómo se pasa el admin actual a Pundit en el contexto de
      backoffice, ya que `current_user` no existe ahí, es `current_admin`;
      puede requerir `pundit_user` override en `Backoffice::BaseController`)
      — app/controllers/backoffice/users_controller.rb,
      posible ajuste en app/controllers/backoffice/base_controller.rb
      → el `pundit_user` override de la tarea 3 ya cubría esto, sin ajuste
      adicional necesario.
- [x] 27. `spec/requests/backoffice/users_spec.rb` (nuevo si no existe, o
      ampliar): caso `superadmin` → funciona igual que hoy; caso `operator`
      → 403/redirect con flash — spec/requests/backoffice/users_spec.rb
      → no existía, creado desde cero. 2/2 pasan.
- [x] 28. Verificación completa: `bundle exec rspec` (suite entera) +
      RuboCop + Brakeman — confirmar verde, ningún test existente cambió de
      expectativa, `verify_authorized` no rompió ninguna acción
      → 174/174 tests, RuboCop 199 ficheros sin ofensas, Brakeman 0 warnings.
