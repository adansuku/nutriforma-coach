# Plan + tasks: NUTRI-040

## Strategy
One vertical slice in the staff backoffice plus seed content as Markdown files; both built in parallel against the file format below.

## Seed file format (`backend/db/manual/<key>.md`)
YAML front matter `title`, `category`, `position`, then the Markdown body. The file name is the `key`.

## Safety net
- Reversibility: revert the PR; the table is additive.
- Rollback plan: the migration is reversible.

## Tasks
- [ ] 1. Migration, model, factory, model specs
- [ ] 2. Policy, controller, routes, Markdown renderer, views, nav, i18n (es/en), request specs
- [ ] 3. `manual:seed` + `db:seed` + specs
- [ ] 4. Seed content: one entry per built feature (`backend/db/manual/`)
- [ ] 5. Coverage audit and full gates
- [ ] 6. User manual chapter, screenshots, schema docs
