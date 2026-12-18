# Plan + tasks: NUTRI-039

## Strategy
Backend document + renderer first, behind a fixed API contract so the app is built in parallel; then the panel screens over the export service; test audit and docs last.

## API contract (fixed)
`GET /v1/plans/pdf?from=YYYY-MM-DD&to=YYYY-MM-DD&include=all|training|nutrition` (JWT, own plan only)
- Defaults: `from` = Monday of the current week in `X-Time-Zone`, `to` = `from + 6`, `include` = `all`.
- 200 `application/pdf`, `Content-Disposition: inline; filename="plan-<from>.pdf"`.
- 422 `{ "error": "…" }`: invalid dates, `to` before `from`, more than 7 days, unknown `include`, nothing planned in the range. 401 without JWT.

## Files to touch
- `backend/`: `Gemfile`, `config/routes.rb`, `config/initializers/sidekiq_cron.rb`, `app/services/process_checkin.rb`, `app/jobs/regenerate_weekly_plans_job.rb`, `app/domain/notification_catalog.rb`, `app/models/{user,coach_client}.rb`, calendar header and client file views, `config/locales/*`
- `mobile/src/`: `api/`, plan screens, `i18n/es.ts`
- `docs/03-api/contrato-api.md` §8, `docs/02-datos/esquema-bd.md`, `docs/04-stack/`, `docs/manual/`

## New files
- `backend/app/services/plan_pdf/`, `backend/app/services/plan_exports/`, `app/models/plan_export.rb`, `app/jobs/{plan_export_job,plan_export_sweep_job}.rb`, `app/jobs/concerns/bounded_retries.rb`, `app/controllers/v1/plan_pdfs_controller.rb`, `app/controllers/backoffice/panel/plan_exports_controller.rb`

## Safety net
- Reversibility: additive table and routes; revert the PR.
- What can break: check-in enqueue arguments, notification catalog lists, account deletion coverage of FKs.
- Rollback plan: revert; the `plan_exports` table can stay.

## Characterization tests (or verification)
- [x] Existing check-in, job, notification and delete-account specs green before and after

## Tasks (15–60 min)
- [x] 1. Gems, fonts, rebuilt dev images — `backend/Gemfile*`, `app/assets/fonts/pdf`
- [x] 2. `PlanPdf::Document` (range, overlap rule, prescriptions, guides, meals, allergens, totals, shopping list) + specs
- [x] 3. `PlanPdf::Renderer` (Prawn, A4, black and white) + specs
- [x] 4. `GET /v1/plans/pdf` + policy + request specs
- [x] 5. `plan_exports` migration, model, create/render services, job, sweep, notice kind + specs
- [x] 6. `BoundedRetries` on regeneration and export jobs, `checkin_id` from `ProcessCheckin` + specs
- [x] 7. App: open / share the week's PDF + Jest
- [ ] 8. Panel: dialog, status card, download, entry points in calendar and client file + request specs
- [ ] 9. Coverage audit against the criteria and the permission matrix; full gates
- [ ] 10. API contract, schema, stack docs; manual chapters with captures
