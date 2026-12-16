# NUTRI-024: Marcar como hecho (entreno, ejercicios y comidas) + kcal consumidas

## Story
Como deportista, quiero marcar como hechos los ejercicios, el entreno y las comidas de mi plan, para ver mi día al día ("1.240 de 2.350 kcal") y que el check-in llegue ya con mis entrenos hechos.

## Goal
Registrar el cumplimiento del plan como **eventos** que sobreviven a la regeneración del plan, con endpoints idempotentes y la app pintando lo que calcula el backend.

## Context
- El plan semanal se regenera *in situ* (`GenerateTrainingPlan`/`GenerateNutritionPlan` hacen `sessions.destroy_all` / `meals.destroy_all` al regenerar la misma semana, p. ej. al cambiar el perfil). Una columna `completed_at` en `sessions`/`session_exercises`/`meals` se perdería en cada regeneración → se descarta.
- `GET /v1/checkins/prepare` devuelve hoy `workouts_done: nil`.
- NUTRI-023 (día real del plan por fecha) **no está mergeado**: este ticket trabaja con el `day` (1–7) del plan y el cálculo de "hoy" que ya hace la app (`plan-day-computed-in-mobile.md`). Cuando entre NUTRI-023, la app pasará a usar `today_day` del backend sin cambiar este contrato.

## Scope
### In scope
- **Tabla de eventos `completions`** (migración aditiva, reversible):
  `id uuid`, `user_id` (FK, not null), `kind` (`exercise` | `session` | `meal`), `entity_id uuid` (session_exercise / session / meal; **sin FK**, para sobrevivir al borrado de la fila del plan), `plan_id uuid` (training/nutrition plan), `week int`, `day int`, `catalog_id uuid` (exercise_id / recipe_id en el momento de marcar, señal para la IA del MVP 3), `source` (`user` | `auto`), snapshot `kcal int`, `protein/carbs/fat float` (solo comidas), `completed_at datetime`, timestamps. Índice único `[user_id, kind, entity_id]` (idempotencia) e índice `[user_id, plan_id]`.
- Modelo `Completion` + service `ToggleCompletion` (marcar/desmarcar) + `CompletionPolicy`-equivalente: autorización por propiedad con Pundit en las policies existentes (`SessionExercisePolicy#complete?`, `MealPolicy#complete?`, nueva `SessionPolicy#complete?`).
- **Endpoints idempotentes** (contrato en `docs/03-api`):
  - `PUT /v1/session-exercises/:id/completion` · `DELETE /v1/session-exercises/:id/completion`
  - `PUT /v1/sessions/:id/completion` · `DELETE /v1/sessions/:id/completion`
  - `PUT /v1/meals/:id/completion` · `DELETE /v1/meals/:id/completion`
  - PUT repetido → 200 con el mismo estado (no duplica); DELETE de algo no marcado → 200 con `completed: false`. Fila ajena o inexistente → 404.
  - Respuesta ejercicio: `{ session_exercise_id, completed, completed_at, session: { id, completed, completed_at } }`.
  - Respuesta sesión: `{ session_id, completed, completed_at }`.
  - Respuesta comida: `{ meal_id, completed, completed_at, intake: { day, consumed: { kcal, protein, carbs, fat }, target: { kcal, protein, carbs, fat } } }`.
- **Regla de sesión**: al marcar el último ejercicio pendiente de una sesión, se crea la completion de la sesión con `source: auto`. Al desmarcar un ejercicio, se borra la completion de la sesión **solo si** era `auto` (una sesión marcada a mano sigue hecha). Marcar la sesión a mano no marca sus ejercicios.
- **Serializers de detalle** (aditivo): cada ejercicio, sesión y comida lleva `completed` (bool) y `completed_at`. `NutritionPlanSerializer.detail` añade `intake_by_day: [{ day, consumed: { kcal, protein, carbs, fat }, target: {…} }]` para cada día con comidas. Consumido = suma de `recipe.kcal/protein/carbs/fat × servings` de las comidas marcadas **del plan actual** (sigue a la receta vigente si hubo sustitución). El objetivo del día es el del plan (`target_kcal`, `protein`, `carbs`, `fat`).
- **`GET /v1/checkins/prepare`**: `workouts_done` = nº de días distintos con completion `session` del último plan de entreno (por `plan_id`), por lo que regenerar la semana no lo pierde.
- **Mobile**:
  - API tipada (`plans.ts`: campos `completed`, `completed_at`, `intake_by_day`; nuevo `completions.ts` con las 6 llamadas).
  - Entreno del día (`training/[id].tsx`): check grande por ejercicio (accesible, ≥44 pt), botón "Siguiente: <ejercicio>" que marca el actual y desplaza al siguiente pendiente; cuando no quedan, "Marcar entreno como hecho" / estado "Entreno completado".
  - Comida del día (`nutrition/[id].tsx`): check grande por comida y cabecera "X de Y kcal" + macros consumidos del día (de `intake`/`intake_by_day`).
  - "Tu día" en Hoy (`plan.tsx`): estado hecho por entreno y comidas + "X de Y kcal".
  - **Optimista con rollback**: el check cambia al instante; si la llamada falla, vuelve al estado previo y se muestra un aviso i18n. Microanimación del check respetando `prefers-reduced-motion`.
  - Check-in: `workouts_done` del `prepare` ya se usa como valor inicial (comprobar y cubrir con test).
- Docs: `docs/02-datos/esquema-bd.md` (COMPLETION), `docs/03-api/contrato-api.md`, manual de usuario (capturas del entreno y la comida con checks).
- Tests: modelo, service, policy, request specs, pantallas.

### Out of scope
- Racha y estadísticas (NUTRI-025).
- Cantidades reales comidas (porciones).
- Fecha real del plan / `today_day` del backend (NUTRI-023).
- Aviso al entrenador de sesión completada (vision.md §Notificaciones, ticket de comunicación).
- Pre-rellenar `adherence` del check-in con las comidas (se deja para NUTRI-025: requiere decidir la fórmula con el socio experto).

## Closed decisions
- **Tabla de eventos** en vez de `completed_at` en las filas del plan: conserva el histórico al regenerar (criterio de aceptación) y da señal de adherencia a la IA, igual que `substitutions`.
- **Desmarcar borra el evento** (no soft-delete): el usuario corrige un error; el estado vigente es la verdad. El histórico que se protege es el de la regeneración del plan.
- **Endpoints `PUT`/`DELETE` sobre un sub-recurso `completion`**: idempotentes por semántica HTTP.
- **Snapshot de macros** en la completion de comida (histórico estable para MVP 3), pero el "consumido del día" que se pinta se calcula sobre la receta vigente del plan actual.
- **Sin NUTRI-023**: se trabaja con `day` del plan; provisional, anotado en `AUTOPILOT.md`.

## Expected behavior
- Normal: marco 3/3 ejercicios del día 2 → la sesión del día 2 pasa a hecha (`source: auto`); `prepare` devuelve `workouts_done: 1`.
- Normal: marco desayuno (450 kcal) y comida (790 kcal) del día 1 → `intake.consumed.kcal = 1240`, `target.kcal = 2350`.
- Edge: PUT dos veces → una sola fila. DELETE sin marcar → 200 `completed: false`. Regenerar la semana → las filas de `completions` siguen y `workouts_done` no baja.
- Edge: sesión marcada a mano + desmarco un ejercicio → la sesión sigue hecha.
- Failure: marcar una comida de otro usuario → 404; sin token → 401. Red caída en la app → el check vuelve atrás con aviso.

## Expected output
Tabla `completions`, 6 endpoints, serializers ampliados (aditivo, no rompe clientes), pantallas con checks.

## Success criteria
- Marcar/desmarcar un ejercicio persiste y se ve al reabrir la app.
- El check-in llega con `workouts_done` pre-rellenado a partir de lo marcado.
- Regenerar el plan no borra el histórico de cumplimiento.
- La app muestra "X de Y kcal" con lo que devuelve la API.

## Architectural impact
- Affected services: backend, mobile
- Referenced decisions: `pundit-scope-first-then-authorize.md`, `plan-day-computed-in-mobile.md`, decisión 3 de `docs/07-decisiones` (evento + estado vigente)
- Requires a new decision?: yes — cumplimiento como tabla de eventos que sobrevive a la regeneración

## Verification without automated tests
### Manual flow
1. `bin/dev up -d`, login, generar planes.
2. `PUT /v1/session-exercises/:id/completion` para todos los ejercicios de una sesión; `GET /v1/training-plans/:id` → sesión `completed: true`.
3. `GET /v1/checkins/prepare` → `workouts_done: 1`.
4. App: abrir entreno, marcar, cerrar y reabrir; abrir comida, marcar y ver "X de Y kcal".
### What to check
- API: idempotencia, 404 ajeno, `intake_by_day`.
- UI: rollback si se corta la API.

## Risks
- Conflicto con NUTRI-023 (mismas pantallas): cambios acotados y aditivos para facilitar el rebase.
- Desmarcar no recalcula nada fuera del día (la racha es NUTRI-025).
