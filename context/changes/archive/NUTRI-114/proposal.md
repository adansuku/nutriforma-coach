# NUTRI-114: Global catalog and block templates for every sport

## Story
As a coach of any sport, I want exercises and ready-made blocks of my sport, so that I plan a client on day one instead of facing an empty library.

## Goal
Every active sport has a useful global catalog and templates that a coach can preview, duplicate and apply.

## Scope
### In scope
- Versioned content: `backend/db/catalog/exercises/<sport>.yml`, `backend/db/catalog/templates/<sport>.yml` (+ `nutrition.yml`), loaded by `catalog:exercises` and new `catalog:templates`, both part of `catalog:seed`.
- Global blocks: `blocks.organization_id` nullable (additive), read-only for organizations, duplicable, appliable.
- API §12: global blocks reachable; panel: library tab «Plantillas de Nutriforma», sport filter on own blocks, templates in the apply dialog.
- Docs and coach manual chapter «Empezar con las plantillas de tu deporte».

### Out of scope
- Catalog images (NUTRI-057/058), the automatic engine (NUTRI-109), the «Gimnasio» sport (NUTRI-115), staff CRUD of templates, the internal admin manual.

## Closed decisions
- **Identity.** Exercises by global name (as today). Templates by a new `blocks.catalog_key` (null for any other block, unique): the expert can rename one without duplicating it.
- **Idempotent sync.** Files are the source of truth of templates: an unchanged one is not touched (same `version`, `updated_at`, rows); a changed one is updated in place and bumps `version`. Nothing missing from the files is deleted; a template is retired with `status: draft`. Invalid content aborts the load (transaction).
- **Exercises.** Same rules as the current seed (steps filled only when blank); in addition `status` is set only on creation for the YAML ones, so staff can retire one. Equipment stays `home` / `gym` / null; the concrete material goes in the name or steps.
- **Engine untouched.** New column `exercises.engine_candidate` (boolean, default true, not null); YAML exercises are created with `false` and `GenerateTrainingPlan` filters on it. Reason: R11 excludes injuries by muscle group and does not know `full_body`; unreviewed content must not be prescribed without a human. Set only on creation.
- **Global block** = `organization_id` NULL; organizations see only published ones. `LibraryItemPolicy` already says: show/duplicate yes, update/destroy no (403).
- **Duplicate** of a global block into an organization is **deep**: every distinct child is copied once (all drafts, `copied_from_id` set, `catalog_key` null), because a slot never crosses organizations. Duplicating an own block stays shallow. Scaling a global one always makes an own copy; `in_place` → 403.
- **Apply.** `Calendar::ApplyBlock` accepts the organization's blocks and published global ones, through API and panel dialog. The calendar side panel keeps listing only own blocks.
- **API list.** `GET /blocks` gains `origin` = `organization` (default, backwards compatible) | `global` | `all`; unknown matches nothing. Blocks serialize `origin`.
- Panel templates live in the library (`/admin/panel/library/templates`): filters sport, kind, search; read-only preview; «Duplicar en mis bloques» → the copy's editor. Own composites cannot contain global blocks.
- **Athlete swap.** `GET /exercises?alternative_to=` (same muscle group, own sport or general; reviewed for reviewed) and the app's «Cambiar» uses it: otherwise the new content would offer padel drills instead of a squat.
- Content is PROVISIONAL until the expert partner validates it.

## Expected behavior
- Normal: a padel coach filters by «Pádel», previews a week, duplicates it, applies the copy to a client.
- Edge: no results → message and clear filters; global draft or another organization's block → 404; assistant duplicates (drafts), cannot edit a template.
- Failure: unknown exercise/recipe/child key or invalid metric in a file → the task fails naming file and key; nothing is saved.

## Success criteria
- Each active sport: ≥ 10 published global exercises and ≥ 2 templates (checked by a spec over the real files); ticket minimums per sport met.
- Running the load twice changes no count, no `updated_at` of templates.
- Engine candidates are the same as before the load.
- Full RSpec, RuboCop and Brakeman green.

## Architectural impact
- Affected services: backend.
- Referenced decisions: blocks-single-table-with-slots, library-on-catalog-tables, permission-matrix-single-poro, nutrition-blocks-leaf-days-totals-on-read.
- Requires a new decision?: yes (global templates).

## Risks
- A path that assumed `organization` present: audit every `Block` consumer (duplicate, scale, draft nutrition, serializers).
- Rolling the migration back fails if global blocks exist: documented, no data loss.
