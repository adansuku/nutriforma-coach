# backend

## Purpose
Rails 8 API that generates and adjusts personalized nutrition and training
plans, plus an internal ERB admin panel for catalogs, users and subscriptions.

## Public endpoints — mobile API (`/v1`, JWT bearer)
- `POST /v1/auth/register` · `POST /v1/auth/login` · `DELETE /v1/auth/logout` → `{ user }`
  (token issued/refreshed in the `Authorization` response header, devise-jwt)
- `GET /v1/users/me` → `User`
- `POST|GET|PATCH /v1/profiles` · `GET /v1/profiles/me` → `Profile`
- `POST|GET|DELETE /v1/profiles/injuries` → `Injury`
- `GET /v1/exercises[/:id]` · `GET /v1/recipes[/:id]` — read-only catalogs
- `GET /v1/training-plans[/:id]` · `POST /v1/training-plans/generate`
- `GET /v1/nutrition-plans[/:id]` · `POST /v1/nutrition-plans/generate`
- `POST /v1/session-exercises/:id/substitute` · `POST /v1/meals/:id/substitute`
- `GET /v1/substitutions` · `GET /v1/adjustments`
- `GET /v1/checkins` · `POST /v1/checkins` · `GET /v1/checkins/prepare`
- `GET|POST /v1/measurements` · `GET /v1/progress`
- `GET /up` — health check

## Admin panel (`/admin`, session auth, `Backoffice::` namespace)
Dashboard · recipes · foods · exercises CRUD · users (show, `PATCH :subscription`) · `ai_review`

## Key domain objects
- `Rules::AdjustmentEngine` — pure PORO, evaluates check-in rules **R1–R11**
  and picks the governing adjustment. Meta-rules: at most one calorie
  adjustment, capped at ±`max_calorie_adjust_pct`; priority **safety (R11) >**
  recovery > adherence > calories > comfort. Adding a rule is one line in
  `RULES`; a new `Adjustment`/`CheckinContext` field needs a default in
  `CheckinRules::Base#build_adjustment` (`Data.define` has no native
  defaults — see decision).
- `Rules::CheckinRules::RuleR11` — safety, top priority. Fires when the
  profile has active `Injury` records; excludes their mapped
  `Exercise#muscle_group` from the next generated `TrainingPlan`
  (`excluded_muscle_groups` on `Adjustment`, consumed independently by
  `GenerateTrainingPlan` — not persisted on the AR `Adjustment` record).
  Escalates to a "consulta a un profesional" message after
  `injury_persistence_weeks` (default 3, PROVISIONAL) of check-in history
  since the injury was reported.
- `Rules::InjuryZoneMap` — PROVISIONAL `Injury#area` (Spanish free text) →
  `Exercise#muscle_group` mapping, pending expert validation. Fail-open: an
  unmapped area excludes nothing (no logging yet).
- `Rules::` also holds `CalorieCalculator`, `MacroCalculator`, `MacroTargets`,
  `TrainingPlanBuilder`, `NutritionPlanBuilder`, `Athlete`, `CheckinContext`, `Config`
- Services: `ProcessCheckin`, `GenerateTrainingPlan`, `GenerateNutritionPlan`,
  `ApplySubstitution`, `BuildAthlete`
- Queries: `ExercisesQuery`, `RecipesQuery`, `ProgressQuery`

## Dependencies
- PostgreSQL tables: users, admins, profiles, injuries, exercises, foods, recipes,
  recipe_foods, training_plans, sessions, session_exercises, nutrition_plans, meals,
  checkins, adjustments, measurements, substitutions
- Redis + Sidekiq (background jobs) · Stripe (payments) · Sentry (errors)

## Catalog seed (`lib/tasks/catalog.rake`)
- `catalog:foods` / `catalog:exercises` / `catalog:recipes` / `catalog:seed`
  (aggregate) — idempotent (`find_or_initialize_by`), hand-curated data,
  `status: "published"`. Invoked unconditionally from `db/seeds.rb` (not
  dev-only) so any environment running `db:seed` gets a catalog the plan
  generators can use. ~55 foods, ~46 exercises (36 strength, 6 per
  level×equipment combo), ~28 recipes (kcal 90-610).
- Verified end-to-end (real seed + real service, not factories) in
  `spec/services/generate_*_plan_seed_spec.rb` — see
  `context/decisions/e2e-specs-against-real-seed.md`.

## Notes
- `ProcessCheckin` is the AR↔domain bridge: persists the check-in, builds the
  context from recent history (weight trend, weeks in deficit, hysteresis), runs
  the engine, stores the `Adjustment` — all in one transaction.
- Rules-engine values are **provisional defaults** pending validation by the
  expert partner (checklist §5 of `docs/05-reglas/motor-reglas.md`).
- Substitutions overwrite the plan row **and** log a `Substitution` event — that
  preference signal feeds the MVP 3 AI and must never be dropped.
- Catalogs have no public CRUD; they are populated from the admin or from
  `lib/tasks/catalog.rake` (seed/demo data).
- R11 reads `Injury` (profile-level, structured `area`), not `Checkin.discomfort`
  (unused free-text field) — see `context/decisions/data-define-shared-factory-for-defaults.md`.
