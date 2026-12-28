# Review: NUTRI-051

## Pre-review checks
`bash novaspec/guardrails/review-checks.sh NUTRI-051 master` → exit 0, but it is a **false green on macOS**: the declared-files step failed with a BSD `awk` syntax error (`match($0, /…/, arr)` is gawk-only) and then printed «tasks.md has no 'Files to touch' section — skipping». No lint/test npm scripts (skipped).

Declared files checked by hand against `git diff --name-only master...HEAD`: all present (`routes.rb`, `nav_helper.rb`, the three controllers, views under `library_exercises/`, `blocks/`, `block_pickers/`, `shared/_exercise_thumb.html.erb`, `hotkey_controller.js` + `block_editor_controller.js` (+ `library_metrics`, `library_image_preview`), the four `panel_{library,blocks}.{es,en}.yml`, request specs, `screens.json`, `docs/manual/entrenador/{biblioteca,bloques}.md`, `vision.md`, `contrato-api.md`).

Gates run by the reviewer in the dev container: panel specs (`spec/requests/backoffice/panel`, `spec/helpers/backoffice/panel`, `spec/controllers/concerns/backoffice/panel`) **270 examples, 0 failures**; RuboCop on the touched Ruby **no offenses**; Brakeman **0 warnings**. Full suite not re-run here (T4 ran it).

## Spec compliance
- [✓] Routes under `/admin/panel`: `library` → redirect to `library/exercises` (index/new/create/edit/update/destroy, `duplicate`, `favorite` PUT/DELETE); `blocks` (CRUD + `duplicate`); pickers `blocks/picker/{exercises,blocks}`. `library`/`blocks` removed from the «Próximamente» constraint and nav (`routes.rb`, `nav_helper.rb:32,70-73`).
- [✓] Library: server-side search + filters sport/type/muscle group/level/origin/status/favourites in a Turbo Frame, `/` hotkey, monogram fallback, own/global + draft chips, favourite toggle (Turbo Stream morph), own exercise form with metrics by sport, image/video URL, status only when allowed; global → read-only 403 page with «Duplicar para editar»; delete in use → flash.
- [✓] Blocks list: kind tabs (training kinds only), search, new, duplicate, delete (in use → flash), draft chip, items count, sport.
- [✓] Session editor: name/sport/session type/tags/description/status (if allowed); inline fields by sport (`BlocksHelper::BASE_FIELDS`/`METRIC_FIELDS`, duration min/s → `duration_seconds`), duplicate row, notes, move up/down + Alt+↑/↓, remove; picker with Enter-adds-first and Esc.
- [✓] Week editor: 7 day columns, tick several days → one slot per day in one gesture, reorder within the day, remove.
- [✓] Program editor: ordered list, «Repetir ×N» (1–52), cumulative offsets rounded to weeks.
- [✓] Save: one form → one `Blocks::SaveBlock` call with `version`; 409 banner keeping the draft; 422 re-render with submitted rows; Cmd/Ctrl+S; unsaved-changes guard; row reveal/flash animations disabled under `prefers-reduced-motion` (`application.css:360-363`).
- [✓] Permissions: scope first (`Block.where(organization_id:, kind: TRAINING_KINDS).find`, `Exercise.library_for(org).find` → 404), then `LibraryItemPolicy` for create/update/publish/destroy/duplicate/favorite (→ 403 page). Assistant gets no status/delete controls; forcing is 403 (specs `blocks_spec.rb:362,424,515,591`, `library_permission_boundaries_spec.rb`).
- [✓] Acceptance criterion: `blocks_spec.rb:233` builds a 4-session week from saved sessions in a single POST.
- [✓] i18n es + en in separate files; manual chapters + screenshots, vision and contract notes, `context/services/backend.md` updated. No migration, no API change.

## Conventions
- Code and comments in English; no hardcoded user-facing copy in the views/JS reviewed (everything through `t(...)`, JS messages passed in via `data-block-editor-messages-value`). Only nit: the key glyphs `Alt`, `⌘S`, `Ctrl+S` in the save bar (`blocks/edit.html.erb:117-119`) are literal. They are standard key names, so this is acceptable.
- XSS: the only `html_safe` is `block_icon` over the static `ICONS` constant (`blocks_helper.rb:89`). All names and queries are ERB-escaped, including inside the picker `<template>` rows and `data-name`. The JS writes only `textContent` and never `innerHTML`. Data-attribute JSON goes through Rails attribute escaping. Image `src` is validated as https by `CatalogImage::HTTPS_URL`.
- Minor duplication: `context`/`library_policy` are defined both in `LibraryExercisesController` (`library_exercises_controller.rb:103-109`) and in the `BlockEditorForm` concern (`block_editor_form.rb:28-34`). Not worth a change now.

## Decisions
- No conflicts. Complies with `backoffice-erb-propio` (ERB + Hotwire, not Avo), `pundit-scope-first-then-authorize` (lookup in the org scope before `authorize`), `permission-matrix-single-poro` (all rules via `LibraryItemPolicy` → `PermissionMatrix`), `blocks-single-table-with-slots`, `library-on-catalog-tables`, `catalog-images-stock-urls` (own image only as URL), `coach-web-session-warden-scope` (`BaseController` untouched).
- Note: the proposal cites `coach-panel-route-group-under-panel`, which lives in `context/decisions/archived/`. That is a doc reference only, and the routes follow it anyway.

## Risks
- **N+1 on programs** (no pagination): `block_length_days` runs `Blocks::TreeQuery` (up to `Schedule::MAX_DEPTH` = 4 queries) once per program in the Programas tab (`blocks/_list.html.erb:31`), per result in the program picker (`block_pickers/blocks.html.erb:41`, up to 30) and per sub-program row in the program editor (`blocks/_program.html.erb:22`). `lists_query_count_spec.rb:37` only covers the Sesiones tab. Acceptable at today's volumes; revisit if programs grow.
- **Program offsets rewritten on save**: the editor recomputes every `day_offset` cumulatively on connect (`block_editor_controller.js:43,362,371-384`) without marking the form dirty. A program saved through the API with gaps or overlaps is silently normalized the next time it is saved from the web. This is consistent with the closed decision («offsets computed in order»), but the API and web semantics differ.
- **409 flow**: the re-rendered form keeps the stale `version` (`blocks_controller.rb:121`, `blocks/edit.html.erb:95`), so the draft on screen can only be copied, not saved. The «Recargar» link (`blocks/edit.html.erb:30`) also triggers the unsaved-changes confirm because the form starts dirty (`blocks/edit.html.erb:74`). This matches the spec (banner + reload); it is a UX note only.
- Safety net from tasks.md: additive only, no migrations; the coming-soon constraint keeps calendar/messages/ai (`coming_soon_spec.rb` updated).

## Blockers
- None.

## Suggestions
- Add the Programas tab (with nested programs) to `lists_query_count_spec.rb`, or batch the lengths with a single tree load per page.
- Consider marking the program editor dirty when the offsets computed on connect differ from the stored ones, so the normalization is visible.
- Fix `novaspec/guardrails/review-checks.sh` to use POSIX `awk` (or `grep -oE`) so the declared-files check works on macOS.

## Verdict
✓ Ready for /nova-wrap
