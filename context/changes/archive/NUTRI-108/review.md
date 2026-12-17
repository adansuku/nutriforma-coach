# Review: NUTRI-108

Base: `master`. Self-review by the orchestrator plus a coverage audit by `test-engineer`; the factory runs the independent review.

## Pre-review checks
- `review-checks.sh`: diff non-empty; no root lint/test scripts; its "Files to touch" step fails with the known BSD `awk` error on macOS.
- Gates: RSpec 3075/0, RuboCop and Brakeman clean, mobile typecheck/lint clean, Jest 347/0, web export OK.

## Spec compliance
- [✓] Sports from `GET /sports`, grid + search, loading/error, unlisted current sport, hint.
- [✓] Generic plan only without an active coach link; coached behaviour unchanged.
- [✓] No migration; trail/road/strength profiles untouched.

## Risks (non-blocking)
- A coached athlete (engine on, unsupported sport) sees the refusal reason only after generating from Today; onboarding does not carry it, and it is not persisted.
- A sports CRUD for staff does not exist; new sports come from `config/sports.yml` or console.

## Blockers
- None.

## Verdict
✓ Approved
