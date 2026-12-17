# Plan + tasks: NUTRI-046

## Strategy
Data first (additive migrations, models, validations), then the pure schedule PORO and the save/duplicate/from-session services with cycle and order rules, then the org-scoped API reusing the library permission flow, then tests audit and docs.

## Files to touch
- `backend/app/models/organization.rb`, `exercise.rb` (has_many block_exercises restrict), `user.rb`.
- `backend/config/routes.rb`, `backend/config/locales/{es,en}.yml`.
- `docs/03-api/contrato-api.md` (§12), `docs/02-datos/esquema-bd.md`, `docs/11-plataforma-entrenador/vision.md`.

## New files
- `backend/db/migrate/*_create_blocks.rb` (blocks, block_exercises, block_slots).
- `backend/app/models/{block,block_exercise,block_slot}.rb`.
- `backend/app/domain/blocks/schedule.rb`.
- `backend/app/services/blocks/{save_block,duplicate_block,save_from_session}.rb`.
- `backend/app/queries/blocks_query.rb`, `backend/app/serializers/block_serializer.rb`, `backend/app/controllers/v1/blocks_controller.rb`.
- Specs for all of the above.

## Safety net
- Reversibility: new tables only; `down` drops them. No existing table changes.
- What can break: exercise deletion in the library (now also blocked by block_exercises; same 422 path).
- Rollback plan: revert the PR and roll back the migration.

## Characterization tests (or verification)
- [x] Existing library destroy spec covers the in-use 422 path (session_exercises); extend with block_exercises.

## Tasks (15–60 min)
- [x] 1. Migration + models `Block`, `BlockExercise`, `BlockSlot` with validations (kind, status, source, sport/session_type, metrics per sport, kind-vs-items, slot rules, same org) + model specs — backend-engineer.
- [x] 2. `Blocks::Schedule` PORO (expand, length_days, depth cap) + spec — backend-engineer.
- [x] 3. Services `Blocks::SaveBlock` (create/update, replace exercises/slots, renumber, cycle check, exercise/child reach, version + stale check), `Blocks::DuplicateBlock`, `Blocks::SaveFromSession` + specs — backend-engineer.
- [x] 4. `BlocksQuery`, `BlockSerializer`, `V1::BlocksController`, routes, i18n es/en + request specs (acceptance criterion, permissions per role, 404/403/409/422) — backend-engineer.
- [ ] 5. Coverage audit vs acceptance criteria and permission matrix; full gates — test-engineer.
- [ ] 6. Docs: API contract §12, DB schema, vision note, AUTOPILOT — docs-writer / orchestrator.
