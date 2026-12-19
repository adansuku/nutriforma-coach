# Plan + tasks: NUTRI-070

## Strategy
Bump the pins, rebuild the dev images, update the lock, run every backend gate and boot the stack.

## Files to touch
- `backend/.ruby-version`
- `backend/Dockerfile`
- `backend/Dockerfile.dev`
- `backend/config/deploy.yml`
- `backend/Gemfile`
- `backend/Gemfile.lock`
- `backend/README.md`
- `context/stack.md`

## New files
- none

## Safety net
- Reversibility: `git revert`, then `bin/dev build`.
- What can break: gem native extensions, connection_pool 3 API.

## Characterization tests (or verification)
- [x] Existing RSpec suite (green on master CI/local gate, PR #95)

## Tasks (15–60 min)
- [x] 1. Bump Ruby to 3.4.13, rebuild dev images, drop connection_pool pin, update lock — backend
- [x] 2. Run gates, build the production image, boot the stack, check warnings
- [x] 3. Update version mentions in docs
