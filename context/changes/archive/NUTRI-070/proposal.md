# NUTRI-070: Backend on Ruby 3.4

## Story
As the owner, I want the backend on Ruby 3.4, so that CI does not turn red when Ruby 3.3 reaches end of life (2027-03-31).

## Scope
### In scope
- Ruby 3.4.13 (latest patch in Docker Hub and `ruby/setup-ruby` on 2026-12-19): `.ruby-version`, both Dockerfiles, `config/deploy.yml` example.
- `Gemfile.lock`; drop the `connection_pool ~> 2.5` pin if the suite passes on 3.x.
- Fix Ruby 3.4 warnings/incompatibilities that show up.
- Docs naming the version (`backend/README.md`, `context/stack.md`).

### Out of scope
- New features, unrelated gem upgrades, schema changes, production deploy.

## Closed decisions
- Stay on 3.4.x, not Ruby 4.
- Update the lock conservatively: only what the change needs (`connection_pool`).
- Rebuild dev images; no database or volume is removed.

## Success criteria
- RuboCop, Brakeman, bundle-audit and RSpec green, no gate weakened.
- Production image (`backend/Dockerfile`) builds.
- `bin/dev up -d` serves :5002 on Ruby 3.4; the Sidekiq worker boots.

## Architectural impact
- Affected services: backend. New decision: no.

## Risks
- Gems leaving Ruby's default set in 3.4: add explicitly only if something fails.
- connection_pool 3 changes its API (keyword args): check Sidekiq/Rails boot and the suite; restore the pin if it breaks.
