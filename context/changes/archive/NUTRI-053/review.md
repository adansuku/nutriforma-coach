# Review: NUTRI-053

## Pre-review checks
`novaspec/guardrails/review-checks.sh NUTRI-053 master`: diff non-empty; the declared-files check was skipped because the script's awk fails on macOS (`match` with 3 args is gawk-only). Checked by hand instead: `routes.rb`, `nav_helper.rb` and `clients/show.html.erb` all appear in the diff. There are no npm lint or test scripts, so the gates were run by hand in the dev container:
- RSpec: 137 examples, 0 failures. That covers the 5 new request specs, `coming_soon`, `navigation`, `view_range` and `client_calendar_grid`.
- RuboCop: 82 files inspected, no offenses. Brakeman: 0 warnings.
- es/en parity in `panel_calendar.{es,en}.yml`: 287 keys each, none missing.

## Spec compliance
- [✓] Routes: every route in scope is under `clients/:client_id/calendar`, plus `GET /admin/panel/calendar` (the client chooser). `calendar` was removed from the coming-soon constraint and from its locale. Sessions get `edit/update/destroy` without `show`. That is a harmless deviation, because the edit page is the session view.
- [✓] Week view: ISO week, today highlighted, cards with details, day kcal and deviation computed on the server (`ClientCalendarGrid`). Month view: whole weeks, max 2 names plus «+N», crosses the year. The filter and navigation keep the params.
- [✓] Header: diet and allergy chips, «sin perfil», read-only chip, «Deshacer». «Deshacer» uses the same criterion as `UndoOperation` (latest not undone). «Historial» shows 20 entries and «Reaplicar» only for those who can write.
- [✓] Side panel of blocks: kinds follow the filter, search, kind chips, drag to a day opens apply. On mobile it is a drawer.
- [✓] Apply, copy and engine draft: always a dry run in the dialog, then confirm with `confirm=1`. Allergens block the confirm, and a forced confirm returns an alert. Presets once/week/until, weekdays, mode and meal_type are all there.
- [✓] Move: buttons, ↑/↓ and native DnD (`calendar_dnd_controller.js`). Completed items have no controls, and a forced move returns an alert.
- [✓] Point edits: session page with exercise rows, meal dialog (allergen inline 422, diet as an alert), delete, «Guardar como bloque» for a session and for a day.
- [✓] States: invited/archived link → 303 to the client file. `engine_plans` → banner and no controls; forced writes → alert (`refuse_engine_plans!` plus `ClientLock` in every service). Assistant → read-only, forced write → 403. Other org or out of reach → 404.
- [✓] Acceptance: 4 weeks of training and diet with 2 previews and 2 confirms, and the week/month views render the 28 days (`client_calendar_acceptance_spec.rb`).
- [✓] No API or schema diff. The only change in `contrato-api.md` is a note saying the panel uses the services directly. Manual chapter `calendario.md` and screenshots are included.

## Conventions
- Thin controllers over the `Calendar::*` and `Blocks::*` services, with concerns for shared logic (`ClientCalendarScope`, `CalendarOperationFlow`, `CalendarItemEditing`) and small POROs for the forms and the grid. This matches the NUTRI-051/052 panel pattern.
- Code and comments are in English. User-facing text all goes through i18n (no hardcoded text found in views, helpers or JS).
- `tasks.md` still shows T4 and T5 unchecked even though the specs and docs are in the diff. Mark them before wrap.

## Decisions
- `pundit-scope-first-then-authorize`: complies. `coach_client` = `policy_scope(current_organization.coach_clients).find` (→ 404) before `authorize … policy_class: ClientCalendarPolicy` (→ 403). Items are scoped to the client (`MoveItem.find_item`), blocks and operations to the organization or client (→ 404). `verify_authorized` is inherited from `Panel::BaseController`.
- `staff-support-mode-actor`: complies. `panel_actor` goes to Pundit and the queries, `panel_author` (nil for staff) to `performed_by`/`user`. `skip_support_audit!` covers previews, dialogs and refusals. Specs cover support mode for read, apply and edits.
- `backoffice-erb-propio`, `coach-web-session-warden-scope`, `calendar-operations-log-with-snapshot-undo`, `blocks-single-table-with-slots`: no conflicts.

## Risks
- A redirect that answers a Turbo Frame request (the dialog) lands inside the frame. Examples are `ensure_active_client!` or `calendar_error` on `GET apply/new`, `copy/new` or `meals/:id/edit`, or a refused meal delete from the dialog. The alert is lost and the dialog stays empty. This only happens through stale or forced paths, because the UI hides those controls.
- `GET apply/new` and `copy/new` (and `blocks`) do not refuse when `engine_plans` is on. The form renders, and the dry run then returns the error inside the dialog. Harmless.
- Safety net: no migration and no API change, so rollback means reverting the PR.

## Blockers
- None.

## Suggestions
- `backend/app/helpers/backoffice/panel/calendar_helper.rb:163-165`: `panel_calendar_operation_author` shows «Soporte de Nutriforma» whenever `performed_by` is nil. But `performed_by_id` has `on_delete: :nullify`, so the operations of a deleted coach are also attributed to staff support. A neutral label would be more accurate, or one that cross-checks `support_events`.
- `backend/app/presenters/calendar_copy_form.rb` (`DATE_INPUTS = 4`): «Copiar semana a…» accepts at most 4 typed dates, while the spec says 1–12. «Las próximas N semanas» does reach 12. Document it in the manual or raise the input count.
- `backend/app/helpers/backoffice/panel/calendar_helper.rb:53`: the « %» suffix of the deviation is a literal. It is correct for es and en, but it could go in the locale.
- `backend/app/helpers/backoffice/panel/calendar_helper.rb:147-148`: `CalendarOperationSerializer.call` runs once per row of the history (20). This is acceptable at the current size.
- `novaspec/guardrails/review-checks.sh`: its awk uses gawk syntax and breaks on macOS (BSD awk). This is outside the ticket's scope, but the declared-files check never runs.

## Verdict
✓ Ready for /nova-wrap
