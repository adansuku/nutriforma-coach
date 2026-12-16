# Plan + tasks: NUTRI-049

## Strategy
Solo backend. Catálogo `sports` + validación → API → motor → backoffice → seed. Luego auditoría de tests/gates y docs.

## Files to touch
- `backend/db/migrate/*_create_sports.rb`, `*_add_metrics_to_exercises.rb` (aditivas)
- `backend/config/sports.yml`, `backend/app/models/sport.rb`, `backend/app/services/sport_catalog.rb`
- `backend/app/models/{exercise,profile}.rb`, `backend/app/serializers/{sport,exercise}_serializer.rb`
- `backend/app/controllers/v1/sports_controller.rb`, `backend/config/routes.rb`
- `backend/app/services/{generate_training_plan,build_athlete}.rb`, `backend/app/controllers/v1/training_plans_controller.rb`, `backend/app/jobs/regenerate_weekly_plans_job.rb`
- `backend/app/controllers/backoffice/exercises_controller.rb`, `backend/app/views/backoffice/exercises/{index,_form}.html.erb`
- `backend/lib/tasks/catalog.rake`, `backend/config/locales/{es,en}.yml`, `backend/spec/**`
- `docs/02-datos/esquema-bd.md`, `docs/03-api/contrato-api.md`, `docs/05-reglas/motor-reglas.md`, `docs/manual/`, `context/`

## Safety net
- Reversibility: `create_table` + `add_column` con default; rollback sin pérdida de datos previos.
- What can break: specs que crean perfiles/ejercicios (validación contra tabla) → `before(:suite)` sync.

## Tasks
### Backend
- [x] B1. Migraciones + `Sport` + `config/sports.yml` + `SportCatalog.sync!` + `catalog:sports` + suite sync + i18n + specs de modelo/servicio.
- [x] B2. Validaciones `Exercise`/`Profile` contra `sports`, `exercises.metrics`, tipo `technique` + specs.
- [x] B3. `GET /v1/sports` + `metrics` en `ExerciseSerializer` + request specs (criterio de aceptación boxeo/pádel).
- [x] B4. Motor: filtro de candidatos, `UnsupportedSport` (422 + job) + specs de regresión.
- [x] B5. Backoffice: select/chips/métricas + request specs.
- [x] B6. Seed de ejercicios por deporte nuevo + spec del seed.
### Quality
- [x] T1. Auditoría de cobertura y gates (rspec, rubocop, brakeman).
- [x] D1. Docs: esquema, contrato, motor-reglas, context/services/backend.md, decisión, manual staff (ejercicios).
