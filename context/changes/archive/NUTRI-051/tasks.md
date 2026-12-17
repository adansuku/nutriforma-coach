# Plan + tasks: NUTRI-051

## Strategy
Orchestrator lays the shared scaffolding (routes, nav, monogram thumb partial, `/` hotkey controller). Then two parallel UI tracks over existing services: Library (exercises) and Blocks (list + session/week/program editors + pickers). Then a test audit + gates, then docs (manual + screenshots, vision/contract notes).

## Files to touch
- `backend/config/routes.rb`, `backend/app/helpers/backoffice/nav_helper.rb`
- `backend/app/controllers/backoffice/panel/{library_exercises,blocks,block_pickers}_controller.rb` (new)
- `backend/app/views/backoffice/panel/{library_exercises,blocks,block_pickers}/**` (new), `shared/_exercise_thumb.html.erb` (new)
- `backend/app/javascript/controllers/{hotkey,block_editor,...}_controller.js` (new)
- `backend/config/locales/panel_library.{es,en}.yml`, `panel_blocks.{es,en}.yml` (new)
- `backend/spec/requests/backoffice/panel/*_spec.rb`
- `tools/screenshots/screens.json`, `docs/manual/entrenador/{biblioteca,bloques}.md`, `docs/11-plataforma-entrenador/vision.md`, `docs/03-api/contrato-api.md` (note)

## Safety net
- Additive only: no migrations, no API change. Rollback = revert the PR.
- Can break: coach nav, coming-soon route constraint (calendar/messages/ai stay).

## Tasks
- [x] T1 Scaffolding: routes, nav, thumb partial, hotkey controller (orchestrator)
- [x] T2 Library: controller, views, filters, own exercise form, duplicate/delete/favourite, request specs (ui-engineer)
- [x] T3 Blocks: list, session/week/program editors, pickers, save/409/422, duplicate/delete, request specs incl. acceptance criterion (ui-engineer)
- [x] T4 Test audit + gates (test-engineer)
- [x] T5 Docs: manual chapters + screenshots, vision, contract note, context/services/backend.md (docs-writer)
- [x] T6 Review + wrap (orchestrator)
