# NUTRI-068: Backend CI back to green

## Story
As the factory owner, I want the Backend CI green on `master`, so that backend PRs can pass the merge gate again.

## Goal
`Lint & security` and `RSpec` jobs pass with every gate intact (RuboCop, Brakeman, bundle-audit, RSpec).

## Context
- `ubuntu-latest` (26.04) + `ruby/setup-ruby` no longer ship Ruby 3.3.0 (pinned in `backend/.ruby-version`); only 3.3.14.
- Brakeman: `EOLRails` — Rails 8.0.5.1 support ended 2026-10-07.
- bundle-audit (2026-12-16): actionpack/actionview/activesupport/actionmailbox/activestorage 8.0.5.1, crass 1.0.7, loofah 2.25.2, msgpack 1.8.3, net-ssh 7.3.3, nokogiri 1.19.4, puma 8.0.2, rack 3.2.6, rails-html-sanitizer 1.7.1, websocket-driver 0.8.2, websocket-extensions 0.1.5.

## Scope
### In scope
- Ruby 3.3.0 → 3.3.14 in `.ruby-version`, `Dockerfile`, `Dockerfile.dev`, `Gemfile.lock` (`RUBY VERSION`).
- Rails `~> 8.0.5` → `~> 8.1.4` (8.1.4.1, patched), `bin/rails app:update` applied with judgement; new framework defaults reviewed.
- Every gem flagged by bundle-audit updated to a fixed version (targeted `bundle update`, not a blanket one).
- Re-evaluate the `json` pin (kept only if Rails 8.1 still breaks with json 3.x).
- Rebuild dev image; `bin/dev up -d` serves on :5002.
- `context/stack.md` versions.

### Out of scope
- New features; changing `runs-on` or removing workflow steps; Ruby 3.4.

## Closed decisions
- Ruby 3.3.14 (latest 3.3 patch on the runner and Docker Hub); stay on 3.3 series (ticket).
- Rails 8.1.4.1: first supported line Brakeman does not flag and that fixes the Rails CVEs.
- `config.load_defaults` → 8.1 only if the new defaults pass the suite; otherwise keep 8.0 and ship `new_framework_defaults_8_1.rb` commented (Rails' standard path). Record the choice.
- `connection_pool ~> 2.5` pin stays (Ruby 3.3).
- No `brakeman.ignore` entries unless a warning cannot be fixed here (justified per entry).

## Expected behavior
- Normal: CI `Lint & security` and `RSpec` green on the PR; local gates green.
- Failure: a gem cannot be updated → document in AUTOPILOT.md, never silence the gate.

## Success criteria
- `bundle exec rubocop`, `brakeman -q` (0 warnings), `bundle-audit check --update` (no vulns), full RSpec green — locally in Docker and in CI.
- Dev stack boots with Ruby 3.3.14 / Rails 8.1.4.1 on :5002.

## Architectural impact
- Affected services: backend
- Referenced decisions: none
- Requires a new decision?: no

## Verification without automated tests
1. `bin/dev build web && bin/dev up -d`
2. `curl -s -o /dev/null -w '%{http_code}' localhost:5002/up` → 200; `/admin` login page renders.

## Risks
- Rails 8.1 behaviour changes break specs: fix code, keep tests intact.
- Gem bumps (puma 8.1, rack 3.2.9) change runtime: covered by full suite + boot check.
