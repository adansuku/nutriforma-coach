# Plan + tasks: NUTRI-024

## Strategy
Backend primero (tabla de eventos + service + endpoints + serializers + prepare),
con el contrato fijado en la spec; en paralelo mobile consume ese contrato.
Después auditoría de tests y gates, y al final docs + manual.

## Files to touch
- `backend/db/migrate/*_create_completions.rb` (aditiva)
- `backend/app/models/completion.rb`, `user.rb` (`has_many :completions`)
- `backend/app/services/toggle_completion.rb`
- `backend/app/policies/{session_exercise,meal}_policy.rb`, `session_policy.rb` (nuevo)
- `backend/app/controllers/v1/{session_exercises,meals,checkins}_controller.rb`, `sessions_controller.rb` (nuevo)
- `backend/config/routes.rb`
- `backend/app/serializers/{training_plan,nutrition_plan}_serializer.rb`, `backend/app/queries/day_intake_query.rb` (nuevo)
- `backend/config/locales/es.yml` (si hay mensajes nuevos)
- `mobile/src/api/plans.ts`, `mobile/src/api/completions.ts` (nuevo)
- `mobile/src/app/(app)/{plan,checkin}.tsx`, `training/[id].tsx`, `nutrition/[id].tsx`, `mobile/src/features/hoy/hoy.ts`
- `mobile/src/i18n/es.ts`
- `docs/02-datos/esquema-bd.md`, `docs/03-api/contrato-api.md`, `docs/manual/`, `tools/screenshots/screens.json`

## Safety net
- Reversibility: migración `create_table` reversible; campos JSON solo añadidos.
- What can break: serializers de detalle (N+1 al calcular `completed`); se precargan las completions del plan en una consulta.
- Rollback plan: revertir el PR y `db:rollback` de una migración aditiva (sin datos previos).

## Characterization tests (or verification)
- [x] Request specs existentes de `training-plans`/`nutrition-plans`/`checkins/prepare` siguen en verde antes de tocar.

## Tasks (15–60 min)

### Backend
- [ ] B1. Migración `completions` + modelo `Completion` (validaciones, scopes) + `User has_many` + model spec.
- [ ] B2. `ToggleCompletion` service (mark/unmark para exercise/session/meal, regla auto de sesión, snapshot de macros, idempotencia) + spec.
- [ ] B3. Policies (`complete?`) + specs; rutas PUT/DELETE `completion`; controladores; request specs (idempotencia, 404 ajeno, 401).
- [ ] B4. Serializers: `completed`/`completed_at` en ejercicio, sesión y comida (sin N+1); `intake_by_day` en nutrición; `intake` en la respuesta de comida + specs.
- [ ] B5. `checkins/prepare` → `workouts_done` desde completions del último plan; spec incluye regeneración de la semana.

### Mobile
- [ ] M1. Tipos y cliente API (`plans.ts`, `completions.ts`) + tests.
- [ ] M2. Entreno: check por ejercicio, "Siguiente: …", marcar entreno; optimista con rollback.
- [ ] M3. Comida: check por comida, "X de Y kcal" + macros del día; optimista con rollback.
- [ ] M4. Hoy ("Tu día"): estado hecho y kcal consumidas; check-in usa `workouts_done` del prepare.
- [ ] M5. Tests de pantalla (marcar, rollback, reabrir).

### Close
- [ ] T1. Auditoría de cobertura vs criterios + gates completos (backend + mobile).
- [ ] D1. Docs: esquema BD, contrato API, manual de usuario + capturas.
