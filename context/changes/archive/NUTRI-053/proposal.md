# NUTRI-053: Calendario del cliente en el panel web (aplicar bloques)

## Story
As a coach (owner/coach of an organization; assistant read-only), I want a week/month calendar of each client's training and diet in the web panel `/admin/panel`, where I apply whole saved blocks to a day, a week or a range in one gesture, so that I can plan a new client's 4 weeks in under 3 minutes.

## Goal
`/admin/panel/clients/:client_id/calendar`: week and month views with sessions and meals per day, a training/diet filter, a side panel of saved blocks (button «Aplicar» or drag onto a day), apply with a conflict/allergy preview, duplicate/copy a week, move items, undo, history with reapply, point edits of a session or meal, and «Guardar como bloque».

## Context
Owner decision 2026-12-17: coach screens live in `/admin` (ERB + Tailwind + Hotwire), the app is athlete-only. The whole domain exists from NUTRI-048 (API §13): `ClientCalendarQuery`, `CalendarItemSerializer`, `Calendar::{ApplyBlock, CopyRange, MoveItem, EngineDraft, UndoOperation, ReapplyOperation, EditSession, EditMeal, DeleteItem}`, `Calendar::Error` (i18n `errors.calendar.*`), `ClientCalendarPolicy` (show? = view_clients, edit? = assign_plans), and `Blocks::{SaveFromSession, SaveFromPlanDay}` (NUTRI-046/047). Panel patterns from NUTRI-051/052 (`Backoffice::Panel::BaseController`, `BlocksController`, `BlockPickersController`, `block_editor` Stimulus, `panel_blocks.*` locales). This ticket is **UI over those services**: no API, no schema change.

## Scope
### In scope
- **Routes** (`backoffice_panel_*`): `GET /admin/panel/calendar` (replaces «Próximamente»: active clients in reach, search, link to each calendar); nested under `clients/:client_id`: `GET calendar` (`view=week|month`, `date=YYYY-MM-DD`, `filter=all|training|nutrition`), `POST calendar/apply`, `POST calendar/copy`, `POST calendar/move`, `POST calendar/engine_draft`, `POST calendar/undo`, `POST calendar/operations/:id/reapply`, `GET calendar/apply/new` and `GET calendar/copy/new` (dialog forms), `GET/PATCH/DELETE calendar/sessions/:id` (+`/edit`), `POST calendar/sessions/:id/save_as_block`, `GET/PATCH/DELETE calendar/meals/:id` (+`/edit`), `POST calendar/days/:date/save_as_block`.
- **Week view** (default; ISO Mon–Sun containing `date`, default today): ≥1024 px 7 columns; <768 px stacked days. Per day: date (today highlighted), sessions (name, type, sport, duration, exercise count, origin chip coach/engine, ✓ completed) and meals (time, type, recipe thumb + name, servings, ✓), day kcal (server: recipe kcal × servings) and, when the covering nutrition plan has `target_kcal`, the `Nutrition::TargetDeviation` chip. Prev/next/today navigation, week ↔ month toggle, filter (all/training/nutrition) — all keep the other params.
- **Month view**: the calendar weeks covering the month (≤ 42 days), compact cells: session names (max 2 + «+N»), meal count + kcal; clicking a day opens its week.
- **Header**: client name, link to client file, diet and allergy chips of the client's profile, «Deshacer» (enabled when `undo_available?`), «Historial» (last 20 operations: kind, block, dates, counts, undone; «Reaplicar» when `reapplicable`).
- **Blocks side panel** (desktop; on mobile, behind a «Bloques» button): `BlocksQuery` for the organization (search, kind tabs following the filter: training kinds / nutrition kinds), each row with «Aplicar» and draggable onto a day.
- **Apply dialog** (Turbo Frame in a native `<dialog>`): block (prefilled when coming from the panel or a drop), `starts_on` (prefilled with the day), presets «Solo este día» / «Toda la semana» (until = Sunday) / «Hasta…» (until date), weekdays checkboxes, mode replace (default) / append, meal_type (only `meal` blocks). Submit → `dry_run` → preview in the dialog: per-date conflicts, warnings (diet/sport/unfilled), blocked allergens (confirm disabled, message) and counts → «Confirmar» posts the same params with `confirm=1` → service → 303 to the calendar at `starts_on` with a flash summary (counts, kept) and «Deshacer».
- **Copy**: «Duplicar semana» (targets `[monday + 7]`) and «Copiar semana a…» (1–12 target dates; quick «las próximas N semanas»), scope = the current filter, mode replace/append; same dry-run preview → confirm.
- **Engine draft** for the shown week (button, dry-run preview → confirm); its errors (`profile_required`, `unsupported_sport`…) show as an alert.
- **Move**: per item «Mover» (date input + optional position) and ↑/↓ within the day; drag a session/meal card onto another day (native HTML5 DnD, Stimulus) posts `move`. Completed items: no move/delete controls.
- **Session edit page**: name, type, sport, duration, notes and exercise rows (exercise picker reused from `blocks/picker/exercises`, sets/reps/rpe/rest/duration/distance/intensity/rounds/notes, add/remove/reorder) → `Calendar::EditSession`; delete (confirm) → `Calendar::DeleteItem`; «Guardar como bloque» (name) → `Blocks::SaveFromSession` → redirect to the new block's editor.
- **Meal edit dialog**: recipe (picker `blocks/picker/recipes`), servings (step 0.25), type, time, notes → `Calendar::EditMeal` (allergen 422 inline; diet warnings as flash); delete. Per day «Guardar día como bloque» → `Blocks::SaveFromPlanDay` (the nutrition plan covering that date + its day) → block editor.
- **Entry points**: nav «Calendario» enabled (no longer coming soon); «Calendario» button on an active client's file.
- **States**: invited/archived link → redirect to the client file with alert; `engine_plans: true` → read-only calendar with a banner (no write controls); assistant → read-only (no write controls; forcing a write → 403 page); a `Calendar::Error` → alert with its i18n message (dialog re-rendered with it when inside the dialog).
- i18n `es` + `en` in new `config/locales/panel_calendar.{es,en}.yml`; request specs; manual chapter `docs/manual/entrenador/calendario.md` + screenshots; vision/README updates.

### Out of scope
- API or schema changes (none needed); SortableJS (native DnD instead); JS e2e (Playwright, NUTRI-066); notifying the client of changes (NUTRI-029/059); toggling `engine_plans` from the panel; `origin: ai`.

## Closed decisions (defaults, provisional → AUTOPILOT.md)
- Drag & drop with native HTML5 DnD in a Stimulus controller, not SortableJS: drops go onto day cells (not a sortable list), no new vendored dependency; every drag has a button alternative.
- Apply/copy/engine-draft always go through a dry-run preview first (two steps) — ticket's «vista previa de conflictos».
- `/admin/panel/calendar` = client chooser (active clients in reach); the calendar itself is per client.
- Day kcal computed server-side in Ruby (recipe kcal per serving × servings), deviation vs the covering nutrition plan's `target_kcal` with the existing provisional bands.
- Invited/archived link → redirect to the client file (the API's 422 `client_not_active` has no page).
- Point edits via full-page session editor (exercise rows) and a dialog for meals.

## Expected behavior
- Normal: Clientes → Ana → Calendario → panel Bloques → «Programa 4 semanas» → Aplicar → starts next Monday → Vista previa (no conflicts) → Confirmar → 4 weeks of sessions; filter Dieta → «Semana tipo 2 200» → Aplicar → Hasta +27 días → Confirmar → 28 days of meals; Deshacer removes the last one.
- Edge: empty calendar (empty state + «Aplicar un bloque»); no blocks (CTA to Bloques); completed items kept (shown in flash); month crossing year; client without profile (no diet chips, engine draft error).
- Failure: allergen → preview blocks confirm; forced confirm → alert; nothing to undo → alert; other org/out of reach → 404; assistant write → 403; engine_plans → banner + 422 alert if forced.

## Success criteria
- Acceptance request spec: a new active client planned for 4 weeks of training + diet from saved blocks with ≤ 4 write requests (2 previews + 2 confirms), and the week/month pages render those 28 days.
- Request specs for every route: render, dry-run preview content (conflicts, warnings, blocked), confirm, copy, move, undo, reapply, engine draft, edits, save as block, permissions (owner/coach/assistant/other org/out of reach), inactive link, engine_plans read-only.
- RSpec, RuboCop, Brakeman green; all text via i18n; manual chapter + screenshots; no API/schema diff.

## Architectural impact
- Affected services: backend (backoffice panel only), tools/screenshots, docs.
- Referenced decisions: backoffice-erb-propio, pundit-scope-first-then-authorize, permission-matrix-single-poro, calendar-operations-log-with-snapshot-undo, blocks-single-table-with-slots, nutrition-blocks-leaf-days-totals-on-read, coach-web-session-warden-scope, staff-support-mode-actor.
- Requires a new decision?: no.

## Verification without automated tests
1. `bin/dev up -d`; sign in at `/admin/sign_in` as the demo coach; open an active client's calendar.
2. Apply a program and a nutrition week with preview; duplicate a week; drag a session to another day; undo; edit a meal; save a day as block.
- No visual verification on a real device (headless browser only).

## Risks
- Large view surface: split partials (day cell, item cards, dialog), keep controllers thin over services.
- Support mode: `panel_actor` may be a `SupportActor` (performed_by/user for services must handle it like NUTRI-075 does for blocks).
