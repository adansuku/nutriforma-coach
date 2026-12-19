# Plan + tasks: NUTRI-040

## Strategy
One vertical slice in the staff backoffice plus seed content as Markdown files; both built in parallel against the file format below.

## Seed file format (`backend/db/manual/<key>.md`)
YAML front matter `title`, `category`, `position`, then the Markdown body. The file name is the `key`.

## Safety net
- Reversibility: revert the PR; the table is additive.
- Rollback plan: the migration is reversible.

## Tasks
- [x] 1. Migration, model, factory, model specs
- [x] 2. Policy, controller, routes, Markdown renderer, views, nav, i18n (es/en), request specs
- [x] 3. `manual:seed` + `db:seed` + specs
- [x] 4. Seed content: one entry per built feature (`backend/db/manual/`)
- [x] 5. Coverage audit and full gates
- [x] 6. User manual chapter, screenshots, schema docs
