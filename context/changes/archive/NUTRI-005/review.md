# Review: NUTRI-005

## Pre-review checks
- Read `proposal.md` (closed decisions: 404-not-403, `Backoffice::UsersController#subscription` as the superadmin-only action, `role` compared against `"operator"` literal).
- Read `tasks.md` in full (28 tasks, all checked off) — the two self-reported bugs (task 15: missing `policy_class:` on `authorize current_user` inferring nonexistent `UserPolicy`; and the `measurements#create` refactor to `build` + `authorize` + `save!`) were traced against the current diff, not just trusted.
- Read all 6 files directly in `context/decisions/` (none archived) — none apply directly to this ticket's domain (API host resolution, clinical logic dedup, `Data.define` defaults, E2E seed specs, lint debt, navigation fail-open). No conflict, no relevant precedent skipped.
- Read `context/services/backend.md`.

## Spec compliance
- **404-not-403 preserved.** Every touched v1 controller keeps the manual scope as the first line before `authorize`: `current_user.profile`, `current_user.training_plans.find`, `current_user.nutrition_plans.find`, `profile.injuries.find`, `owned_session_exercise` (`SessionExercise.joins(session: :training_plan).where(training_plans: {user_id: current_user.id})`), `owned_meal` (`Meal.joins(:nutrition_plan).where(nutrition_plans: {user_id: current_user.id})`). No controller was changed to do a bare `Model.find(params[:id])` ahead of the scope. Confirmed via full diff read (`backend/app/controllers/v1/*`) — no blocker here.
- **`Backoffice::UsersController#subscription` gated to superadmin, `index`/`show` ungated.** `backend/app/controllers/backoffice/users_controller.rb:18` adds `authorize @user, policy_class: AdminPolicy` only inside `subscription`; `index`/`show` (lines 8-14) are untouched. Verified Pundit's `Authorization#authorize` infers `query ||= "#{action_name}?"` (`pundit-2.5.2/lib/pundit/authorization.rb:90`), so this correctly resolves to `AdminPolicy#subscription?` — not a bug, standard Pundit convention.
- **No untouched user-owned v1 resource left uncovered.** Cross-checked `config/routes.rb` against the controllers reviewed: `v1/users#me` and `v1/progress#show` operate only on `current_user` with no ID param (no cross-user vector, correctly left unauthorized); `v1/exercises`, `v1/recipes` are read-only published catalogs (explicitly out of scope). Backoffice `recipes`/`foods`/`exercises`/`ai_review` CRUD controllers are untouched — confirmed no accidental partial gating (see Risks §e).

## Conventions
- RuboCop (rails-omakase, project config): 199 files inspected, 0 offenses.
- The "record is the User/self when no individual record exists" pattern (`CheckinPolicy#index?/create?`, `MeasurementPolicy#index?`, `TrainingPlanPolicy#index?/generate?`, `NutritionPlanPolicy#index?/generate?`, `SubstitutionPolicy#index?`, `AdjustmentPolicy#index?`) is applied consistently across every policy that needed it — same `record.id == user.id` shape, same doc-comment convention explaining why. No policy silently skips authorization because "there's no natural record" — each such action still calls `authorize current_user, :action?, policy_class: XPolicy`.
- `InjuriesController#index`/`create` authorize the parent `Profile` via `ProfilePolicy#show?`/`#update?` rather than a per-injury check — reasonable, since there is no individual `Injury` yet in those two actions (same rationale class as the User-as-record pattern above), and `destroy` correctly switches to authorizing the concrete `Injury` via `InjuryPolicy`.

## Decisions
- No contradiction found against any live decision in `context/decisions/`. None of the six decisions there (API host resolution, clinical-logic dedup, `Data.define` defaults, E2E seed specs, lint debt, navigation fail-open) intersect with authorization/Pundit; NUTRI-005's own proposal.md is the operative spec here and was followed (see Spec compliance).

## Risks
**(a) Full suite + linters, run twice for flakiness:**
- RSpec run 1: 174 examples, 0 failures.
- RSpec run 2: 174 examples, 0 failures (no flakiness observed).
- RuboCop: 199 files inspected, no offenses detected.
- Brakeman: 27 controllers / 18 models / 23 templates scanned, 0 errors, 0 security warnings.
All numbers match tasks.md's claimed 174/174, 199 files clean, 0 Brakeman warnings.

**(b) `authorize current_user` / `authorize` grep for missing `policy_class:`:**
Grepped every `authorize` call in `backend/app/controllers/`. All 8 call sites that target `current_user` (a `User` AR instance that would otherwise resolve to the nonexistent `UserPolicy`) explicitly pass `policy_class:`:
`substitutions_controller.rb:9`, `checkins_controller.rb:10,18,29`, `adjustments_controller.rb:9`, `nutrition_plans_controller.rb:11,23`, `measurements_controller.rb:10`, `training_plans_controller.rb:11,23`. Confirmed via `PolicyFinder#find` (pundit-2.5.2) that omitting `policy_class:` here would indeed raise `Pundit::NotDefinedError` (not just a style nit) — the task-15 fix is real and complete, no regression elsewhere.
The backoffice call (`authorize @user, policy_class: AdminPolicy`) also correctly overrides what would otherwise resolve to `UserPolicy` (nonexistent) — intentional and correct.

**(c) `verify_authorized` control-flow tracing:**
Traced every action in every controller with `after_action :verify_authorized` (`ProfilesController`, `InjuriesController`, `CheckinsController`, `MeasurementsController`, `TrainingPlansController`, `NutritionPlansController`, `SessionExercisesController`, `MealsController`, `SubstitutionsController`, `AdjustmentsController`). All actions are short, linear, with no early `return`/`render`/private-method-that-returns before their `authorize` call. No path found that would execute without hitting `authorize` (which would raise `Pundit::AuthorizationNotPerformedError` loudly instead — confirmed this is working by the fact all 174 specs pass with `verify_authorized` active).

**(d) `SessionExercisePolicy`/`MealPolicy#substitute?` redundancy check:**
Confirmed `record.session.training_plan.user_id` (`SessionExercisePolicy`) and `record.nutrition_plan.user_id` (`MealPolicy`) match the actual model associations: `SessionExercise belongs_to :session` → `Session belongs_to :training_plan` → `TrainingPlan belongs_to :user`; `Meal belongs_to :nutrition_plan` → `NutritionPlan belongs_to :user`. The `owned_session_exercise`/`owned_meal` scoped finds use the identical join path (`joins(session: :training_plan).where(training_plans: {user_id: current_user.id})` / `joins(:nutrition_plan).where(nutrition_plans: {user_id: current_user.id})`), so `authorize record` is genuinely redundant-but-safe, not a no-op masking a scoping bug — both layers agree on the same ownership path.

**(e) Backoffice catalog controllers untouched:**
`backend/app/controllers/backoffice/{ai_review,exercises,foods,recipes}_controller.rb` read in full — none has any `authorize`/Pundit reference; all CRUD actions remain open to any signed-in Admin regardless of role, exactly as proposal.md scoped out. No accidental partial gating introduced.

**(f) `AdminPolicy#subscription?` string comparison:**
`backend/app/policies/admin_policy.rb:8` calls `user.superadmin?`, which is `Admin#superadmin?` (`role == "superadmin"`, `backend/app/models/admin.rb`). `Admin::ROLES = %w[superadmin operator]` — English literal, confirmed matching the DB values per proposal.md's stated context. Not a Spanish string, not a silent-always-deny bug. `spec/factories/admins.rb` defaults `role { "operator" }`, and `admin_policy_spec.rb` explicitly builds both `superadmin`/`operator` admins and asserts `subscription?` true/false respectively — test evidence agrees with the static trace.

No genuine authorization gap found: every action that should deny (cross-user access, operator-on-superadmin-action) does deny, both by the pre-existing manual scope (404 path) and by the new Pundit layer (403/redirect path in backoffice, defense-in-depth in v1). No action that should permit was found blocked.

## Blockers
None.

## Suggestions
- None blocking. Optional future cleanup (not required for this ticket): `InjuriesController#index`/`create` reuse `ProfilePolicy#show?`/`#update?` rather than adding dedicated `InjuryPolicy#index?`/`#create?` predicates — consistent with the ticket's own reasoning in tasks.md task 8, but worth a one-line note in the policy file for the next person wondering why `InjuryPolicy` doesn't define `index?`/`create?` (it already has a comment-free rationale in the controller; a matching note in `InjuryPolicy` itself would close the loop). Not required to merge.

## Verdict
✓ Ready for /nova-wrap
