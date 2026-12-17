# Plan + tasks: NUTRI-107

## Strategy
Contrato cerrado en la spec; backend y mobile en paralelo; auditoría, review y docs al final.

## Files to touch
- `backend/config/rules_engine.yml`, `backend/config/locales/{es,en}.yml`, `training_plan_serializer.rb`
- `mobile/src/app/(app)/{plan,training/[id]}.tsx`, `api/plans.ts`, `i18n/es.ts`
- `docs/03-api`, `docs/05-reglas`, `docs/manual`

## New files
- `backend/app/domain/rules/run_session_guide.rb` y su spec

## Safety net
- Reversibility: revert del PR (sin cambios de BD).
- What can break: forma del detalle del plan.
- Rollback plan: revert.

## Characterization tests
- [x] Specs y Jest existentes del detalle en verde antes de tocar

## Tasks
- [x] 1. PORO, config, i18n, serializer y RSpec — backend
- [x] 2. Detalle y Hoy + Jest — mobile
- [x] 3. Auditoría de cobertura y gates
- [x] 4. Contrato, motor de reglas y manual con capturas
