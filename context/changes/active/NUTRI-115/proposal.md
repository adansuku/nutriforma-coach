# NUTRI-115: «Gimnasio» sport and multisport demo

## Story
As a personal trainer at a gym, I want «Gimnasio» as a sport and a demo with clients like mine, so that the product does not look like a running app.

## Goal
Gym athletes pick their own sport first and get a plan; the demo and the manual show gym, padel, boxing, Hyrox and trail.

## Scope
### In scope
- Sport `gym` (first position), sharing the strength catalog and templates.
- Demo organization (`demo:seed`) and `manual.*` accounts (`tools/screenshots/seed.mjs`) multisport; manual captures regenerated.
- Running-only wording in general screens made neutral or sport-dependent (app, panel, manual).
### Out of scope
- Deleting existing development profiles or data; app redesign (NUTRI-110…113); engine rules; new catalog content.

## Closed decisions
- **`gym`**: session types `strength, conditioning, mobility, recovery`; metrics `sets, reps, weight_kg, rir, rpe, rest_seconds`; `engine_supported: true`; position 1, the rest shift by one. The engine treats it as `strength` (non-runner split, strength MET). Icon `barbell-outline`; `strength` moves to `flash-outline` so they differ.
- **Shared content**: `Sport::SHARED_CONTENT = { "gym" => ["strength"] }` and `Sport.content_keys(key)` → own key first, then shared. Every *filter by sport* of exercises or blocks uses it: `/exercises` (`sport`, `alternative_to`), library exercises, blocks/templates, AI candidates, staff catalog filter and image batches. One way: filtering by «Fuerza» does not include gym rows. No rows are duplicated, no migration.
- **No «other sport» warning** when a strength block is applied to a gym client (`BlockChecks` uses `content_keys` of the client's sport).
- **Rollout**: row created by `catalog:sports` (part of `catalog:seed`), not by a migration, like any sport (decision `sports-catalog-table-i18n-names`).
- **Demo organization**: 7 clients — gym ×2, padel ×2, boxing, hyrox, trail. Each one planned by the coach with a published Nutriforma week template of their sport (`catalog_key`), repeated for 8 weeks, plus the nutrition week; check-ins and messages for all. No engine client remains in the organization; the standalone athlete (Álex Moreno, running) still shows the engine.
- **Retired demo accounts** (`client.running@`, `client.strength@`): `demo:seed` does not delete them (ticket: nothing is deleted); the explicit `demo:clear` does.
- **`manual.*`**: Laura Martín (`manual.cliente`) gym, engine plan with a session today; Nuria Gil (`manual.plan`) gym, coach plan from own gym blocks; Javier Torres (`manual.vinculado`) padel, empty calendar where the captures apply a padel template. Organization renamed «Estudio Vidal». Existing rows are updated through the public API, never deleted.
- **Run guide capture** uses the standalone demo athlete (running).
- **Goal event** `competition` («Otra prueba o competición»): new option of the goal screen, first for non-runners and last for trail/road. `event_type` has no enum, phases already fall back; only labels are added (app, panel, PDF).

## Expected behavior
- Normal: filter «Gimnasio» → gym and strength items; gym profile without coach → strength sessions every training day.
- Edge: unknown sport filter → matches nothing, as today; profile not loaded in the goal screen → runner order is not assumed, all options shown.
- Failure: a missing template makes `demo:seed` load the catalog; if still missing it fails naming the key, rolling back.

## Success criteria
- «Gimnasio» first in `GET /v1/sports`, the app selector and the panel selects.
- The demo coach side lists gym, padel, boxing, Hyrox and trail clients; running `demo:seed` twice leaves the same rows.
- `manual.cliente@nutriforma.dev` sees a gym session in Hoy.
- RSpec, RuboCop, Brakeman, typecheck, lint, Jest green; texts via i18n (es/en backend).

## Architectural impact
- Affected services: backend, mobile. Decisions: sports-catalog-table-i18n-names, global-block-templates.
- Requires a new decision?: yes (shared content between sports).

## Risks
- A sport filter left out: grep every `sport:` query; spec per query.
- Hardcoded sport lists in specs, docs and manual («diez deportes»): update.
