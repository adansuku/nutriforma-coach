# NUTRI-051: Editor de bloques de entrenamiento en el panel web

## Story
As a coach (owner/coach/assistant of an organization), I want to browse my exercise library and build training sessions, weeks and programs from saved blocks in the web panel `/admin/panel`, so that I plan training in seconds instead of adding exercises one by one.

## Goal
In the backoffice coach panel, «Biblioteca» and «Bloques» stop being «Próximamente»: a searchable exercise library with own exercises, a session editor with inline prescription, and week/program editors that compose whole saved blocks.

## Context
Owner decision 2026-12-17: coach screens live in `/admin` (ERB + Tailwind + Hotwire, NUTRI-073); the Expo app is athlete-only. The domain already exists: library (§11, NUTRI-045: `Library::SaveItem/DuplicateItem/DestroyItem/Favorites`, `Library::ExercisesQuery`, `LibraryItemPolicy`), blocks (§12, NUTRI-046: `Blocks::SaveBlock/DuplicateBlock`, `BlocksQuery`, `Blocks::Schedule`, `Blocks::TreeQuery`, `Blocks::StaleVersion`) and sports (NUTRI-049). This ticket is **web UI over those services: no migration, no API change**. An earlier Expo-based spec is in branch `archive/expo-coach-editor-nutri051` (reference only).

## Scope
### In scope
- Routes under `backoffice_panel` (`/admin/panel`): `library` → `library/exercises` (index, new, create, edit, update, destroy; member `duplicate`, `favorite` PUT/DELETE); `blocks` (index, new, create, edit, update, destroy; member `duplicate`); pickers for the editors: `blocks/picker/exercises` (library search) and `blocks/picker/blocks` (saved sessions / weeks / programs). `library` and `blocks` leave the «Próximamente» constraint; the nav shows them as real items.
- **Library** (`/admin/panel/library/exercises`): server-side search (debounced, Turbo Frame) + filters sport / type / muscle group / level / origin (own|global) / status / favourites; `/` focuses the search. Rows with image or brand monogram fallback, own/global and draft/published chips, favourite toggle. Create/edit own exercise (name, type, sport, muscle group, equipment, level, metrics allowed by the sport, image URL, video URL, status if allowed). Global → read-only, «Duplicar para editar» (own draft → edit). Delete own (422 in use → flash).
- **Blocks list** (`/admin/panel/blocks`): kind tabs Sesiones / Semanas / Programas (training kinds only), search, «Nuevo», duplicate, delete (in use → flash), status chip, items count, sport.
- **Session editor** (`new?kind=training_session`, `edit`): name, sport, session type (by sport), tags, description, status (if allowed); ordered rows with inline fields by sport, duplicate row, notes, move up/down (buttons + Alt+↑/↓), remove; add from the library picker (search, Enter adds the first match and keeps the picker open, Esc closes).
- **Week editor**: 7 day columns (L–D); pick a saved session and tick **several days at once** → one slot per day in one gesture; reorder within the day, remove.
- **Program editor**: ordered list of weeks/sub-programs; «Añadir» from the picker and «Repetir ×N» appends the same item N times; offsets computed in order (cumulative length rounded to weeks).
- Save: one form → one `Blocks::SaveBlock` call (rows replaced) with `version` (stale → 409 page state: banner «El bloque ha cambiado» + reload, keeping the user's draft on screen); 422 re-renders with errors and the submitted rows; Cmd/Ctrl+S saves; unsaved-changes guard. Microanimations (row reveal/highlight) respecting `prefers-reduced-motion`.
- Permissions mirror `LibraryItemPolicy`: assistant creates/edits drafts only (no status control, no delete); coach publishes/deletes own; owner all; other org → 404; forbidden → 403 page.
- i18n `es` + `en` (separate locale files per section), request specs, manual chapter + screenshots, vision/contract notes.

### Out of scope
- Nutrition blocks, recipe/food library (NUTRI-052); applying blocks to a calendar (NUTRI-053); AI (055/056); image upload/generation (058); drag-and-drop; favourites on blocks; pagination; schedule preview page; JS e2e tests (Playwright, NUTRI-066).

## Closed decisions (defaults, provisional → AUTOPILOT.md)
- Whole-block form + Stimulus editing on the client (rows from `<template>`), one PATCH replacing rows — matches `SaveBlock`'s replace semantics and the optimistic `version`.
- Reorder with buttons + Alt+↑/↓ (no drag-and-drop dependency; accessible, touch-friendly).
- Inline fields by sport (`Sport.metrics_for`): columns `sets`, `reps`, `rest_seconds`, `rounds`, duration (`duration_minutes`/`work_seconds` → `duration_seconds`, edited in minutes for `duration_minutes`, seconds for `work_seconds`), `distance_m`; others (`rir`, `rpe`, `weight_kg`, `pace`, `heart_rate_zone`, `elevation_gain_m`, `power_watts`) go to `metrics`; `intensity` and `notes` always. No sport → all base columns.
- Image fallback = brand monogram tile; own image only as URL (upload in NUTRI-058).
- Program offsets cumulative (week 7 days; program child = its `length_days` rounded up to 7).
- Pickers are server-rendered Turbo Frames (search on the server, same queries as the API).
- Locale keys in `config/locales/panel_library.{es,en}.yml` and `panel_blocks.{es,en}.yml`.

## Expected behavior
- Normal: Bloques → Semanas → Nuevo → name → pick «Fuerza A» → tick L, X, V → Añadir → pick «Carrera suave» → J → Guardar: a 4-session week, no exercise added, < 1 min.
- Edge: empty library/blocks (empty state + CTA); global exercise (read-only, duplicate to edit); block or exercise in use (delete → flash 422 message); assistant (no status/delete controls; forcing → 403); child from another org (422 from service).
- Failure: stale version → 409 banner + reload; validation errors → 422 inline; other org's block → 404.

## Success criteria
- Request spec: a 4-session week built from saved session blocks in a single POST (acceptance criterion) + full permission/edge coverage.
- RSpec, RuboCop, Brakeman green; all text via i18n; manual chapter + screenshots updated.

## Architectural impact
- Affected services: backend (backoffice), tools/screenshots, docs.
- Referenced decisions: backoffice-erb-propio, coach-panel-route-group-under-panel, pundit-scope-first-then-authorize, permission-matrix-single-poro, blocks-single-table-with-slots, library-on-catalog-tables.
- Requires a new decision?: no.

## Verification without automated tests
1. `bin/dev up -d`; sign in at `/admin/sign_in` as a demo coach.
2. Biblioteca: search, filter, `/`, create own exercise, duplicate a global one. Bloques: session with 3 exercises (Alt+↑/↓, duplicate row), week with 4 sessions, program repeating the week ×4.
- No visual verification on a real device (headless browser only).

## Risks
- Client-side editor state: keep the DOM as the source of truth (hidden fields per row), no JSON state; server re-render on errors.
- Large libraries: server-side search, picker limited to 30 results.
