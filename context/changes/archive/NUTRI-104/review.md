# Review: NUTRI-104

Reviewed: `git diff master...HEAD` (commits 27bf318..628b047). The uncommitted
`docker-compose.dev.yml` change is not part of this ticket and was ignored.

## Pre-review checks
`review-checks.sh NUTRI-104 master` exits 0: diff non-empty; no `Files to touch`
section, no npm lint or test scripts. RSpec, RuboCop, Brakeman and the 375 px
browser check were not run in this review (Docker and database off limits).

## Spec compliance
- [✓] No horizontal page scroll at 375 px (defects 1, 6): wrapping headers, scrollable table boxes, `relative` on the organizations list. Checked in the markup only; T5 records the browser check.
- [✓] Shared date and weight formatting (defects 2, 4): `Backoffice::FormatHelper`, reused by `panel_date` / `panel_kg`; support log keeps the time. The calendar screens keep their own short formats.
- [✓] Coach link on user detail (defect 3): active link, organization link, coach, status, since; empty state; memberships card kept. Page stays staff-only, with specs.
- [✓] Tab titles (defect 5): enforced in both layouts, not doubled.
- [✓] Invite-member error (defect 7): `autofocus` without JavaScript, `reveal-error` with Turbo. Specs check the attributes, not the scrolling.
- [✓] Invitation copy by link count (defect 6 of the proposal, ticket 8), and two-letter avatars (ticket 9).
- [✓] Texts via i18n in es and en.
- [✓] Request specs for defects 2, 3 and 7.

## Conventions
- `backend/app/helpers/backoffice/panel/clients_helper.rb:118`: `panel_invite_link_count` repeats the `APP_WEB_URL` parsing of `panel_web_join_url` (line 109). The two can drift.
- `backend/app/views/backoffice/organizations/_support_event.html.erb:217`: trailing space left after the `datetime` attribute.
- Manual and screenshots updated, as CLAUDE.md requires.

## Decisions
- No conflicts.

## Risks
- No schema, API or mobile changes.
- `tasks/README.md` and moving the ticket to `tasks/done/` are still pending (due at wrap).

## Blockers
- None.

## Suggestions
- Extract the normalized web origin into one private method used by both invite helpers.
- Remove the trailing space in `_support_event.html.erb`.
- Outside this ticket: the awk in `novaspec/guardrails/review-checks.sh` (three-argument `match`) errors on macOS, so the declared-files check would be skipped even if `tasks.md` had that section.

## Verdict
✓ Ready for /nova-wrap
