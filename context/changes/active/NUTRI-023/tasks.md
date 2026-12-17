# Plan + tasks: NUTRI-023

## Strategy
Primero el dato en backend (PORO puro de calendario + zona horaria por cabecera
+ `meal_times`), luego serializers/controladores con request specs de fechas
fijas (`travel_to`). Fijado el contrato, mobile consume los campos nuevos y
elimina el cálculo de día en cliente. Al final tests de cobertura, docs y
manual.

## Files to touch
- `backend/app/domain/rules/plan_calendar.rb` (nuevo, PORO puro)
- `backend/app/controllers/v1/base_controller.rb` — zona del request (`X-Time-Zone`)
- `backend/db/migrate/*_add_meal_times_to_profiles.rb` (aditiva)
- `backend/app/models/meal.rb` (`DEFAULT_TIMES`), `profile.rb` (validación, `resolved_meal_times`)
- `backend/app/serializers/{training_plan,nutrition_plan,profile}_serializer.rb`
- `backend/app/controllers/v1/{training_plans,nutrition_plans,profiles}_controller.rb`
- `backend/app/services/generate_{training,nutrition}_plan.rb` (`starts_on` en la zona del usuario)
- `backend/config/locales/es.yml`
- `mobile/src/api/{client,plans,profile}.ts`, `mobile/src/features/hoy/hoy.ts`
- `mobile/src/app/(app)/{plan,profile}.tsx`, `nutrition/[id].tsx`, `meal-times.tsx` (nuevo)
- `mobile/src/i18n/es.ts`
- `docs/03-api/contrato-api.md`, `docs/02-datos/esquema-bd.md`, `docs/manual/`, `tools/screenshots/screens.json`

## Tasks

### Backend
- [ ] B1. `Rules::PlanCalendar` PORO + spec (date_for(day), ends_on, today_day, period, days with rest).
- [ ] B2. `X-Time-Zone` in `V1::BaseController` (`Time.use_zone` around action; invalid → app default) + request spec.
- [ ] B3. Migration `profiles.meal_times` jsonb default {} null false; `Meal::DEFAULT_TIMES`; `Profile` validation (known keys, HH:MM) + `resolved_meal_times`; i18n errors; model specs.
- [ ] B4. Serializers: training/nutrition detail + list add the calendar fields; meals carry `time` and are ordered by day then time; `ProfileSerializer` adds `meal_times`. Controllers permit `meal_times`; `PUT /profiles` regenerates only on generation-field changes.
- [ ] B5. Generators set `starts_on` with `Time.zone.today` (request zone).
- [ ] B6. Request specs with fixed dates (Wednesday case, rest day, finished, upcoming, TZ boundary, meal_times 422, no regeneration on meal_times-only update).

### Mobile
- [ ] M1. `client.ts` sends `X-Time-Zone`; types in `plans.ts`/`profile.ts` updated.
- [ ] M2. Hoy uses `today_day`/`period`/`days`; rest explicit; finished/upcoming states; "Tu día" ordered with "Desayuno · 8:00"; remove `planDayIndex`.
- [ ] M3. Comida del día: 7-day selector (weekday initial from `date`), default `today_day` or 1.
- [ ] M4. "Horario de comidas" screen from Perfil, saves `meal_times`.
- [ ] M5. Screen tests with fixed dates.

### Close
- [ ] T1. Coverage audit + full gates (backend + mobile).
- [ ] D1. Docs: API contract, DB schema, user manual + screenshots.
