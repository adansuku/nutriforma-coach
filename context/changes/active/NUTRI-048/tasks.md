# Plan + tasks: NUTRI-048

## Strategy
Data first (additive migrations, `calendar_operations`), then pure POROs (week grid, expansion of nutrition leaves, tiling), then the write core (`Calendar::Writer` + `ApplyBlock` with dry-run/conflicts/allergens, undo, reapply), then copy/move/edits/engine draft, then the API, then a coverage audit and docs.

## Files to touch
- `backend/app/models/{training_plan,nutrition_plan,session,session_exercise,meal,block,coach_client}.rb`.
- `backend/app/domain/blocks/schedule.rb` (nutrition leaves, same training output).
- `backend/app/services/{generate_training_plan,generate_nutrition_plan}.rb` (expose the draft without persisting).
- `backend/app/serializers/{training_plan,nutrition_plan}_serializer.rb`, `backend/app/controllers/v1/{training_plans,nutrition_plans,exercises,recipes}_controller.rb`.
- `backend/config/routes.rb`, `backend/config/locales/{es,en}.yml`.
- `docs/03-api/contrato-api.md` (§13), `docs/02-datos/esquema-bd.md`, `docs/11-plataforma-entrenador/vision.md`, `context/services/backend.md`.

## New files
- Migrations (plan columns, `calendar_operations`), `app/models/calendar_operation.rb`.
- `app/domain/calendar/{week_grid,tiling}.rb`.
- `app/services/calendar/{writer,apply_block,copy_range,move_item,undo_operation,reapply_operation,engine_draft,edit_session,edit_meal,allergen_check}.rb` (names indicative).
- `app/policies/client_calendar_policy.rb`, `app/controllers/v1/client_calendars_controller.rb` (+ operations), `app/serializers/calendar_*`.
- `context/decisions/calendar-operations-log-with-snapshot-undo.md`.

## Safety net
- Reversibility: only additive columns (with defaults) and one new table; every migration has a `down`.
- What can break: athlete plan list order and serializers (mobile reads `list[0]`), generators (refactor to expose drafts), `Blocks::Schedule` output for the NUTRI-046 schedule endpoint.
- Rollback plan: revert the PR and roll back the migrations.

## Characterization tests (or verification)
- [x] Existing specs for plans, generators, `Blocks::Schedule`, blocks API green before and after (full suite run in each task).

## Tasks (15–60 min)
- [x] 1. Migrations + models: `origin`/`source_block_id` on plans, sessions, meals; extra snapshot columns; `calendar_operations` + `CalendarOperation`; `Session` type validation; model specs — backend-engineer.
- [x] 2. POROs `Calendar::WeekGrid` and tiling/weekday filter + `Blocks::Schedule` nutrition leaves (training output unchanged); pure specs — backend-engineer.
- [x] 3. `Calendar::Writer` (find/create plan window, snapshot copy of session/exercises/meals, replace/append, completed kept, payload) + `Calendar::ApplyBlock` (dry-run, conflicts, allergen block, diet/sport warnings, span limit, active link) + undo + reapply; service specs incl. the 8-week acceptance — backend-engineer.
- [ ] 4. Copy range, move item, point edits (session, exercises, meal, delete), engine draft (generators expose drafts); service specs — backend-engineer.
- [ ] 5. API: policy (`assign_plans`/`view_clients`), controller + routes (`calendar`, `apply`, `copy`, `move`, `undo`, `operations`, `reapply`, `engine-draft`, edits), serializers, i18n es/en, athlete plan list order + new fields + private items in own plan; request specs — backend-engineer.
- [ ] 6. Coverage audit vs acceptance criteria and permission matrix; full gates — test-engineer.
- [ ] 7. Docs: API contract §13, DB schema, vision note, decision, context/services/backend.md — docs-writer.
