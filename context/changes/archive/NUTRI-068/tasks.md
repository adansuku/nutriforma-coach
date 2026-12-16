# Plan + tasks: NUTRI-068

## Strategy
Bump Ruby first (CI can boot), then Rails 8.1 + targeted gem updates for audit, then app:update defaults, then gates in Docker and CI.

## Files to touch
- `backend/.ruby-version`, `backend/Dockerfile`, `backend/Dockerfile.dev`: Ruby 3.3.14
- `backend/Gemfile`, `backend/Gemfile.lock`: Rails 8.1, patched gems, json pin review
- `backend/config/application.rb`, `backend/config/environments/development.rb`, `backend/config/deploy.yml`: `app:update` output kept with judgement (load_defaults 8.1)
- `backend/app/controllers/**` + 2 request specs: `:unprocessable_entity` → `:unprocessable_content` (Rack deprecation)
- `context/stack.md`: versions

## Safety net
- Reversibility: revert the PR (no migrations, no data changes).
- What can break: boot, admin (Propshaft/importmap), Devise/JWT, Sidekiq.
- Rollback plan: `git revert`, `bin/dev build web`.

## Characterization tests (or verification)
- [x] Current gates recorded: brakeman 1 warning (EOLRails), bundle-audit 11 gems vulnerable, RSpec suite is the safety net.

## Tasks (15–60 min)
- [x] 1. Ruby 3.3.14 in `.ruby-version`, Dockerfiles, Gemfile.lock; rebuild dev image — backend/
- [x] 2. Rails 8.1.4.1 + targeted update of every audited gem; review json pin — Gemfile/Gemfile.lock
- [x] 3. `bin/rails app:update` with judgement; framework defaults decision — backend/config, backend/bin
- [x] 4. Full gates green in Docker (rspec, rubocop, brakeman, bundle-audit); dev stack up on :5002 — backend/
- [x] 5. Update `context/stack.md` versions — context/
