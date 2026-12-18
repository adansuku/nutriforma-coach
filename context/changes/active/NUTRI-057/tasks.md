# Plan + tasks: NUTRI-057

## Strategy
Backend foundation first (Active Storage, tables, models, `Images::*` adapter, preview job), then the two screens (panel for owners, backoffice for staff) over the same services, then deploy bits, test audit and docs.

## Files to touch
- `backend/config/application.rb`, `config/environments/*.rb`, `config/storage.yml` (new): enable Active Storage.
- `backend/app/jobs/ai_generation_sweep_job.rb`: also time out stale image generations.
- `backend/config/routes.rb`, settings view, staff nav, locales `es`/`en`.
- `backend/Dockerfile`, `backend/config/deploy.yml`, `.kamal/secrets` docs: storage volume and image keys.
- `docs/02-datos/esquema-bd.md`, `docs/03-api/contrato-api.md` §11, `docs/11-plataforma-entrenador/vision.md`, `docs/manual/`, `tools/screenshots/screens.json`.

## New files
- Migrations: active_storage tables, `image_styles`, `image_generations`.
- `app/models/image_style.rb`, `app/models/image_generation.rb`, `config/images.yml`.
- `app/services/images/{config,provider,fal_provider,openai_provider,fake_provider,http,prompt_builder,start_preview,run_preview,save_style,result,error}.rb`, `app/jobs/image_preview_job.rb`.
- `app/policies/image_style_policy.rb`; panel + staff controllers and views.

## Safety net
- Reversibility: all migrations additive and reversible; no existing column touched.
- What can break: enabling Active Storage on an api_only app with uuid ids (attachments `record_id` must be uuid).
- Rollback plan: revert the PR and roll back the three migrations.

## Tasks (15–60 min)
- [x] 1. Enable Active Storage (uuid ids, storage.yml, analyzers/variants off) — backend config + migration
- [x] 2. `image_styles` / `image_generations` migrations + models + validations + `effective_for` + factories + model specs
- [x] 3. `config/images.yml` + `Images::Config` (providers, models, prices) + specs
- [x] 4. `Images::Provider` build rule, `FakeProvider` (Zlib PNG), `FalProvider`, `OpenaiProvider`, `Images::Http` + specs with HTTP double
- [x] 5. `Images::PromptBuilder`, `Images::SaveStyle` (active switch), `Images::StartPreview`, `Images::RunPreview`, `ImagePreviewJob`, sweep + specs
- [x] 6. `ImageStylePolicy` (configure_organization) + specs
- [x] 7. Panel screens `/admin/panel/settings/image_styles` (index/new/edit/destroy, previews create/show with polling) + Settings link (owner) + request specs
- [x] 8. Staff screens `/admin/image_styles` (global) + staff nav + request specs
- [x] 9. i18n es/en for every text
- [x] 10. Deploy: Dockerfile storage dir, Kamal volume, FAL_KEY/OPENAI_API_KEY documented (+ production queue adapter fixed to Sidekiq)
- [ ] 11. Test audit vs acceptance criteria and permission matrix; full gates
- [ ] 12. Docs: schema, contract §11, vision, manual chapter + screenshots
