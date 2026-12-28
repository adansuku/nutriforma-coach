# Global block templates: nullable `organization_id` + `catalog_key`, synced from YAML

**Date**: 2026-12-19

## Decision
Nutriforma templates (NUTRI-114) are rows of `blocks` with `organization_id`
NULL (additive migration: relaxes NOT NULL) and a unique `catalog_key`
(required on a global block, forbidden on an organization's one). The source of
truth is versioned YAML (`backend/db/catalog/templates/<sport>.yml` +
`nutrition.yml`); `catalog:templates` (part of `catalog:seed`,
`Catalog::TemplateLoader`) syncs by `catalog_key`: creates the missing ones,
leaves unchanged ones untouched, updates changed ones in place (`version + 1`),
never deletes (retire with `status: draft`), all-or-nothing in a transaction.
A global block only composes global blocks. Duplicating one into an
organization is a **deep copy** (`Blocks::DuplicateBlock`): every distinct
child once, all drafts, `copied_from_id` set, `catalog_key` NULL, because a slot
never crosses organizations. Organizations see only published globals, apply
them (`Calendar::ApplyBlock`) and cannot edit them (`LibraryItemPolicy`).
Exercises from YAML are created with `engine_candidate: false`, so
`GenerateTrainingPlan` ignores them until the expert reviews each one.

A template's description talks to the coach, so it never becomes the athlete's
session notes: neither applied directly nor through the session copies (see
`context/gotchas/block-description-becomes-athlete-notes.md`).

## Discarded alternative
- **Copy the templates into every organization** (seed on sign-up): N copies to
  keep in sync, a template fix never reaches existing organizations, and the
  coach's own list starts full of blocks they did not make.
- **A separate `block_templates` table**: duplicates the model, the API,
  the editor, the apply flow and the slot/exercise tables for one flag.
- **Identity by name** (as exercises have): renaming a template in the YAML
  would create a duplicate and orphan the old one. `catalog_key` lets the
  expert rename freely.

## Why
One model and one apply path for own and global blocks; the files are
reviewable by the expert partner in a PR; reloading is safe in any environment.

## Accepted cost
- The migration cannot be rolled back while global blocks exist (it would
  restore NOT NULL): it fails without losing data.
- Every `Block` consumer must tolerate a missing organization (audited in the
  ticket).
- Deep copy on duplicate creates several drafts per week or program.
- Content is PROVISIONAL until the expert partner validates it
  (`docs/05-reglas/motor-reglas.md` §5, point 13).
