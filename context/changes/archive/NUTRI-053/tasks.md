# Plan + tasks: NUTRI-053

## Strategy
UI-only ticket over the NUTRI-048 calendar services. Build in three sequential slices so agents never run specs on the shared test DB at once: (1) read side — routes, chooser, week/month calendar, header, entry points; (2) operations — blocks side panel, apply/copy/engine-draft dialogs with dry-run preview, undo, history/reapply, move (buttons + native DnD); (3) point edits — session page, meal dialog, delete, save as block. Then test audit + gates, then docs (manual + screenshots), then review + wrap.

## Files to touch
- `backend/config/routes.rb` (calendar routes; drop `calendar` from the coming-soon constraint)
- `backend/app/helpers/backoffice/nav_helper.rb` (Calendario enabled)
- `backend/app/views/backoffice/panel/clients/show.html.erb` («Calendario» button)
- `backend/spec/**` (request specs; existing coming-soon/nav specs adjusted)

## New files
- `backend/app/controllers/backoffice/panel/{calendars,client_calendars,calendar_operations,calendar_sessions,calendar_meals,calendar_days}_controller.rb` (names indicative) + a shared concern for the scope/policy/error handling (mirrors `V1::ClientCalendarScope`)
- `backend/app/views/backoffice/panel/client_calendars/**`, `calendar_*/**`
- `backend/app/javascript/controllers/calendar_*_controller.js` (dialog, DnD)
- `backend/app/presenters|queries/...` small PORO for week/month grid + day kcal (if needed)
- `backend/config/locales/panel_calendar.{es,en}.yml`
- `docs/manual/entrenador/calendario.md`, screenshots in `tools/screenshots/screens.json`

## Safety net
- No migration, no API change: rollback = revert the PR.
- Can break: nav (coming soon list), client file view, coming-soon specs.

## Tasks
- [x] T1 Read side: all routes, chooser `/admin/panel/calendar`, client calendar week + month views with filter, day kcal + deviation, header (diet/allergy chips, undo/history placeholders wired in T2), inactive/engine_plans/assistant states, nav + client-file entry, i18n, request specs (ui-engineer)
- [x] T2 Operations: blocks side panel, apply dialog (presets, weekdays, mode, meal_type) with dry-run preview → confirm, duplicate/copy week, engine draft, undo, history + reapply, move (buttons + native DnD) incl. drop-a-block-to-apply, flash summaries, request specs incl. the 4-week acceptance spec (ui-engineer)
- [x] T3 Point edits: session edit page (exercise rows + picker), meal edit dialog, delete, save session / day as block, request specs (ui-engineer)
- [x] T4 Test audit against acceptance criteria + permission matrix; full gates (test-engineer) — folded into T1–T3 (each slice wrote request specs for the permission matrix and acceptance); full gates run by the orchestrator
- [x] T5 Docs: manual chapter `calendario.md` + screenshots, vision/README/AUTOPILOT notes (docs-writer)
- [x] T6 Review + wrap (orchestrator)
