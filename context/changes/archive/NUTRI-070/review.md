# Review: NUTRI-070

Base: `master`. The change is uncommitted in the working tree (8 files).

## Pre-review checks
- `review-checks.sh NUTRI-070 master` exits 0: diff non-empty; no lint or test script at the root.
- Its "Files to touch" check did **not** run: the `awk` call uses gawk-only syntax and fails on macOS (pre-existing tooling bug). Checked by hand instead: the 8 declared files match `git diff HEAD --name-only`.
- Gates (RuboCop, Brakeman, bundle-audit, RSpec 4956/0, production image build, dev boot) were run by the implementer and not re-run here.

## Spec compliance
- ✓ Ruby 3.4.13 in `.ruby-version`, `Dockerfile`, `Dockerfile.dev` and the `config/deploy.yml` example. CI and deploy workflows use `ruby/setup-ruby` with `working-directory: backend`, so they pick up `.ruby-version`.
- ✓ `connection_pool` pin removed. The only resolved gem change in the lock is 2.5.5 → 3.0.3 (conservative update, as decided).
- ✓ Docs naming the version updated (`backend/README.md`, `context/stack.md`); no other Ruby 3.3 mention found by `git grep` (excluding `mobile/`, archived changes and done tasks).
- ✓ Out of scope respected: no features, schema changes or other gem upgrades.
- ✓ Sidekiq worker boots and processes jobs on 3.4.13 (container logs).

## connection_pool 3 compatibility
No app code or config calls `ConnectionPool` directly. Checked the locked callers against the installed 3.0.3 sources:

| Caller | Usage | Result |
|---|---|---|
| activesupport 8.1.4.1 `RedisCacheStore`, `MemCacheStore` | `new(**pool_options)` | OK (neither store is configured) |
| sidekiq 8.0.10 `redis_connection.rb` | `new(timeout:, size:)` | OK |
| sidekiq 8.0.10 `scheduled.rb` | `TimedStack.new`, `<< 0`, `pop(timeout:)`, `rescue Timeout::Error` | OK: `<<` still aliases `push`, and `ConnectionPool::TimeoutError < Timeout::Error` |
| redis-client 0.30.0 `pooled.rb` | `new(**kwargs)`, `with(**options)`, `shutdown(&:close)` | OK |
| anthropic 2.22.0 (allows `>= 2, < 4`) | `new(size:)`, `with(timeout:)` | OK |

Production-only paths: `cache_store` is `:solid_cache_store` and `config/cable.yml` uses `solid_cable`; both are database-backed and pass nothing to `connection_pool`. `rate_limit` goes through that cache store. `config/initializers/sidekiq.rb` passes only `url`. Kamal/SSHKit and Bundler use their own pool classes.

## Conventions
- No issues. Removing the pin also removes its now-obsolete comment.

## Decisions
- No conflicts.

## Risks
- CI has not run on 3.4.13 yet (nothing is pushed); it is the first check outside the local Docker images.
- `ruby/setup-ruby` and Docker Hub availability of 3.4.13 is taken from the proposal, not re-checked (the image build confirms the Docker side).
- The dev worker logs show repeated `ActiveJob::DeserializationError` retries for E2E users that no longer exist. This is leftover data in dev Redis, unrelated to this change.
- Rollback: `git revert` and `bin/dev build`, as in the safety net.

## Blockers
- None.

## Suggestions
- Outside this ticket: fix the gawk-only `match()` in `novaspec/guardrails/review-checks.sh`, which silently skips the declared-files check on macOS.

## Verdict
✓ Ready for /nova-wrap
