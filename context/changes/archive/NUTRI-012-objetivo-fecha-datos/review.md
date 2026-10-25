# Review: NUTRI-012-objetivo-fecha-datos

## Pre-review checks
`bash novaspec/guardrails/review-checks.sh NUTRI-012-objetivo-fecha-datos master` → exit 0.

```
✓ Diff is non-empty.
awk: syntax error at source line 5
 context is
	      if (match($0, >>>  /[`"]?([\.a-zA-Z0-9_\/-]+\.[a-zA-Z0-9]+)[`"]?/, <<<
awk: illegal statement at source line 5
awk: illegal statement at source line 5
ℹ︎ tasks.md has no 'Files to touch' section — skipping declared-files check.
ℹ︎ No lint script — skipping.
ℹ︎ No test script — skipping.
```

Note: the "Files to touch" check did not actually run — it failed silently
due to a script bug, not because the section is missing. `novaspec/guardrails/review-checks.sh:46`
uses `match($0, /regex/, m)`, the three-arg gawk extension for capture
groups, which macOS's built-in BSD `awk` doesn't support (`syntax error`).
`tasks.md` does have a `## Files to touch` section (line 10). This is a
guardrail tooling defect (non-blocking for this ticket, worth a follow-up
fix to the script itself), not a finding about the diff. I cross-checked
the declared files manually (see Conventions/Spec compliance below) — all
declared files are present in the diff.

Lint/test skip is correct: this is a Ruby/Rails backend, `npm`/`pnpm`/`yarn`
scripts don't apply. RuboCop, Brakeman and RSpec were run manually per the
project's actual toolchain (see Risks).

## Spec compliance
- [✓] `GOAL` table, 1–N from `PROFILE`: `backend/db/migrate/20260924075909_create_goals.rb`, `Goal#belongs_to :profile`, `Profile#has_many :goals, dependent: :destroy` (`backend/app/models/profile.rb:8`).
- [✓] `PHASE` table, FK to `GOAL`, structure only: `backend/db/migrate/20260924075910_create_phases.rb`, `Phase#belongs_to :goal` (`backend/app/models/phase.rb`). No calculation logic present, matches "NUTRI-013 owns the engine" scoping.
- [✓] `phase_id` nullable FK on `TRAINING_PLAN`: `backend/db/migrate/20260924075912_add_phase_id_to_training_plans.rb` (`null: true`), `TrainingPlan#belongs_to :phase, optional: true` (`backend/app/models/training_plan.rb:7`).
- [✓] Migrations additive/reversible, no backfill: all three are `create_table`/`add_reference`, no `up`/`down` needed (Rails infers reversal), confirmed no data-touching statements.
- [✓] `GOAL` CRUD via `/profiles/:id/goals`: `backend/app/controllers/v1/goals_controller.rb` (index/create/update/destroy), routes nested under `resource :profile` in `backend/config/routes.rb:41-44`.
- [✓] `PHASE` read-only, nested under goal: `backend/app/controllers/v1/phases_controller.rb` (index/show only), route `resources :phases, only: %i[index show]` nested under `goals` (`backend/config/routes.rb:43`).
- [✓] `docs/02-datos/esquema-bd.md` and `docs/03-api/contrato-api.md` updated with `GOAL`/`PHASE` sections, the `PROFILE.goal` vs `GOAL` naming-collision note, and the new endpoints.
- [✓] RSpec: model specs (`goal_spec.rb`, `phase_spec.rb`), request specs (`goals_spec.rb`, `phases_spec.rb`), policy spec (`goal_policy_spec.rb`), including an explicit regression test for profiles without a `Goal` (`goals_spec.rb:74-85`).
- [✓] 422 on missing `target_date`: `goals_spec.rb:33-38`, backed by `Goal` model validation (`validates :target_date, presence: true`) and the shared `ActiveRecord::RecordInvalid` → `unprocessable_entity` handler in `ApplicationController`.
- [✓] Decision registration deferred to `/nova-wrap`, as stated in `proposal.md` ("se registrará vía `/write-decision` en `/nova-wrap`") — correctly not present yet; not a gap at this stage.
- [✓] Out-of-scope items respected: no changes to `Rules::*`, no phase-assignment logic, no mobile UI changes, no backfill.

Independently re-verified (not just trusted from the provided context):
- `RAILS_ENV=test bundle exec rspec` (full suite, inside the running `nutriforma-coach-web-1` container): **198 examples, 0 failures**.
- `bundle exec rubocop` on all touched/new backend files: **14 files inspected, 0 offenses**.
- `bundle exec brakeman -q`: **0 errors, 1 warning** (pre-existing `EOLRails` notice on Rails 8.0.5.1, unrelated to this change).

## Conventions
- Follows the `Injury` pattern closely and deliberately, as planned: same controller shape (`profile`-scoped `find`, `after_action :verify_authorized`, plain serializer `.call`), same policy shape (`owner?` via `record.profile.user_id == user.id`).
- `GoalsController`/`PhasesController` correctly deviate from a bare `InjuriesController` copy where required by Pundit's action-inference: `PhasesController#index` explicitly passes `authorize goal, :show?` (not bare `authorize goal`, which would resolve to the non-existent `GoalPolicy#index?` and 403 by `ApplicationPolicy`'s deny-by-default). This is documented inline (`phases_controller.rb` history via `tasks.md` task 18) and verified correct by reading `GoalPolicy` (only defines `show?`/`update?`/`destroy?`).
- Naming, frozen_string_literal headers, comment style (English, pointing at `docs/02-datos/esquema-bd.md`/`docs/03-api`) all match surrounding files (e.g. `training_plan.rb`, `injury_policy.rb`).
- `STATUSES`/`PHASE_TYPES` constants with `allow_nil: true` inclusion validation match the open/extensible-enum approach the proposal calls for (any sport from day one), consistent with existing `Profile::GOALS`/`SPORTS` string-array pattern rather than Rails `enum`.
- Error bodies: no custom rescue in the new controllers — correctly relies on the existing centralized `ApplicationController` (`rescue_from RecordNotFound/RecordInvalid/Pundit::NotAuthorizedError`), consistent with `{ "error": "..." }` API convention and avoids duplicating logic already in place for `InjuriesController`.
- `tasks.md`'s "Files to touch" section (`backend/config/routes.rb`, `backend/db/schema.rb`, `docs/02-datos/esquema-bd.md`, `docs/03-api/contrato-api.md`) matches the actual diff exactly (verified manually, see Pre-review checks note). `backend/app/models/profile.rb` and `backend/app/models/training_plan.rb` are modified but only mentioned inline inside tasks 5/6, not listed in the "Files to touch" summary — minor documentation-completeness gap, not a blocker (both are one-line, directly-implied association additions).
- No dead code, stray prints, or leftover imports found in the new/changed files.

## Decisions
- No conflict with `pundit-scope-first-then-advocate` (`context/decisions/pundit-scope-first-then-authorize.md`): both controllers scope manually first (`profile.goals.find`, `goal.phases.find`) and layer `authorize` on top, exactly the mandated pattern — a cross-user goal/phase ID returns 404, not 403 (verified by `goals_spec.rb:61-71` and `phases_spec.rb:21-27`).
- No conflict with `lint-debt-fix-dont-silence.md` — no linter suppressions introduced; RuboCop is clean with 0 offenses on the new files, nothing silenced.
- No conflict with `data-define-shared-factory-for-defaults.md` — scope is Rails `ActiveRecord` models, not the `Data.define` rules engine; not applicable.
- `e2e-specs-against-real-seed.md`, `injury-area-closed-selector.md`, `navigation-gate-fail-open.md`, `api-base-hosturi-over-platform.md`, `clinical-logic-single-source-of-truth.md` — none apply to this change's surface (mobile/UI, generator E2E seeding, clinical logic); no conflicts.
- No live decision is contradicted anywhere in the diff.

## Risks
- Migration ordering risk (flagged in `proposal.md`): verified safe — `create_goals` (20260924075909) → `create_phases` (20260924075910) → `add_phase_id_to_training_plans` (20260924075912), strictly increasing timestamps, each FK's target table exists before the FK is added. `schema.rb` reflects version `2026_09_24_075912`, confirms migrations ran cleanly.
- Guardrail script (`novaspec/guardrails/review-checks.sh`) has a portability bug (BSD `awk` vs. gawk-only `match(...,...,array)`) that silently skips the declared-files check on macOS. Not a risk to this ticket's correctness (manually cross-checked, all clear) but worth a follow-up ticket/fix so future reviews on macOS don't lose this guardrail silently.
- `PROFILE.goal` vs. `GOAL` naming collision: explicitly called out and documented in `docs/02-datos/esquema-bd.md` (new `GOAL` section opens with the distinction) as planned — mitigates the confusion risk noted in `proposal.md`.
- No regression risk found: `training_plans.phase_id` is nullable with no backfill, `TrainingPlan#belongs_to :phase, optional: true`, and the explicit regression request spec (`goals_spec.rb:74-85`) confirms a profile with no `Goal` still serves its `TrainingPlan` unchanged. Full suite green (198/198) with no baseline test broken.

## Blockers
None.

## Suggestions
- Fix `novaspec/guardrails/review-checks.sh`'s "Files to touch" awk extraction to work under BSD awk (or shebang it to force gawk) so the guardrail doesn't silently no-op on macOS in future reviews.
- Consider adding `backend/app/models/profile.rb` and `backend/app/models/training_plan.rb` to `tasks.md`'s "Files to touch" summary list for completeness (they're currently only mentioned inline in individual tasks).

## Verdict
✓ Ready for /nova-wrap
