# Plan + tasks: NUTRI-115

## Strategy
Backend sport first (everything depends on it), demo on top of the templates, app wording in parallel, then captures and docs.

## Safety net
- Reversibility: `active: false` on the sport; demo is rebuilt by its task. No migration.
- What can break: sport filters, demo specs, manual captures.

## Tasks
- [ ] 1. Sport `gym`: `config/sports.yml`, es/en names, `Sport.content_keys`, engine specs — backend
- [ ] 2. Use `content_keys` in every exercise/block filter by sport and in `BlockChecks` — backend
- [ ] 3. Label of the goal event `competition` in panel and PDF (es/en) — backend
- [ ] 4. Demo organization with 7 multisport clients on templates; `demo:clear` removes retired accounts; specs — backend
- [ ] 5. Goal screen option `competition` ordered by sport, neutral placeholder, Jest — mobile
- [ ] 6. `tools/screenshots`: multisport `manual.*`, run capture with the demo athlete, updated waits and clicks — tools
- [ ] 7. Docs (API, schema, rules engine, README.dev) and user manual with regenerated captures — docs
- [ ] 8. Coverage audit and full gates
