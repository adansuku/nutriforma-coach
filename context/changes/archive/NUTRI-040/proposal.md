# NUTRI-040: Manual interno en el panel de administración

## Story
As a Nutriforma staff member, I want to read and edit short manuals per feature inside `/admin`, so that the team knows what each part does without reading code.

## Goal
A «Manuales» section in the staff backoffice: index grouped by category, detail, create/edit/delete, seeded with one entry per feature already built.

## Context
`CLAUDE.md` asks for these manuals inside the admin panel and there is no place for them. Its «(Avo)» is stale: the panel is the ERB backoffice.

## Scope
### In scope
- Model `ManualEntry` (`manual_entries`, additive migration): `key` (seed id, unique, nullable), `title`, `category`, `position`, `body` (Markdown).
- Staff backoffice: nav item, index, detail, new/edit form, delete. `ManualEntryPolicy`.
- Markdown rendered with `kramdown`, output sanitized with an allowlist.
- Seed files `backend/db/manual/*.md` (Spanish) + idempotent `manual:seed`, run by `db:seed`.
- User manual chapter `docs/manual/staff/manual-interno.md` with captures.

### Out of scope
- Versioning/history, public API, coach or athlete access, rich editor, image upload, search.

## Closed decisions
- Markdown, not a rich editor (ticket: simpler, matches how docs are written).
- Permissions (provisional): any staff `Admin` reads, creates and edits; only `superadmin` deletes.
- Coaches never see it (redirect to their panel, as every staff screen).
- Categories are a closed list in the model, names via i18n: `training`, `nutrition`, `tracking`, `catalog`, `ai`, `accounts`, `coaching`, `operations`.
- Seeding only creates entries whose `key` is missing: staff edits are never overwritten. A deleted seeded entry comes back on the next seed.
- Manual content is data (Spanish), not i18n; every UI string goes through i18n.

## Expected behavior
- Normal: index lists categories in fixed order, entries by `position`, then title.
- Edge cases: empty manual shows an empty state; `key` is not editable from the form.
- Failure: blank title/body or unknown category → 422 with errors; unknown id → backoffice 404; operator delete → «no autorizado».
- Raw HTML, `javascript:` links and event handlers in Markdown never reach the page.

## Success criteria
- Menu «Manuales» in `/admin` with index and detail.
- An entry can be created and edited without touching code.
- At least one entry per built feature after `db:seed`.

## Architectural impact
- Affected services: backend. Referenced decisions: backoffice-erb-propio. New decision: no.

## Risks
- New gem: dev images need `bin/dev build`.
- Seed content drifting from the code: it is editable in the panel.
