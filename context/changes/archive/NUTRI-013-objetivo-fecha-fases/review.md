# Review: NUTRI-013-objetivo-fecha-fases

## Pre-review checks
This branch has no commits yet — all changes are in the dirty working tree
(`git diff master...feature/NUTRI-013-objetivo-fecha-fases` is empty;
`git log master..HEAD` is empty too). Confirmed this is expected for this
stage (review happens before `/nova-wrap` commits). Diffed against the
working tree instead: `git diff master -- backend docs` (tracked files) +
direct reads of the 4 new untracked files + their 4 new specs. Non-empty,
14 tracked files changed (195 insertions / 21 deletions) + 8 new files.

No migrations touched (`git diff master -- backend/db` is empty, including
`schema.rb`) — matches the proposal's "no hay migraciones nuevas esperadas."
Confirms nothing destructive and nothing additive-schema either; this
ticket is pure application logic on top of NUTRI-012's existing tables.

## Spec compliance
- [✓] `Rules::PhaseDurations` — PROVISIONAL `event_type → {min_weeks,
  base_pct, build_pct, peak_pct, taper_pct}` with generic fallback
  (fail-open for uncatalogued `event_type`, mirrors `InjuryZoneMap`):
  `backend/app/domain/rules/phase_durations.rb`. Percentages sum to 1.0 for
  every catalogued entry and the fallback; unit spec covers known/unknown/
  case-insensitive/nil.
- [✓] `Rules::PhaseAssigner` — pure PORO under `app/domain/rules/`, no Rails
  dependency, computes 4 phases backward from `target_date`:
  `backend/app/domain/rules/phase_assigner.rb`. Verified: taper always ends
  exactly on `target_date` (`build_phases` walks backward from
  `target_date`), no gaps/overlaps (`starts_on == previous ends_on + 1`),
  base never starts before today (`weeks_until` clamps to `[1, ∞)`).
  Short-deadline compression drops earliest phases first (base → build →
  peak) rather than extending past today or shrinking below 1 week/phase —
  matches the spec's edge case exactly ("nunca se bloquea... comprimidas").
- [✓] `Rules::ViabilityCheck` — pure PORO, compares weeks available vs.
  `min_weeks`, returns `ok`/`warning` + i18n message key, never blocks:
  `backend/app/domain/rules/viability_check.rb`. Language-agnostic
  (`message_key`, resolved at the serializer), consistent with
  `Rules::Adjustment`'s own `notes_key` convention.
- [✓] `Services::AssignPhases` — orchestrates `PhaseAssigner` +
  `ViabilityCheck`, persists `Phase` rows in a single transaction, mirrors
  `ProcessCheckin`'s AR↔domain bridge shape: `backend/app/services/
  assign_phases.rb`. Spec confirms rollback on a failed `Phase#create!`
  (invalid `phase_type`) leaves `goal.phases.count == 0`, and confirms
  idempotent re-assignment (`destroy_all` + recreate) doesn't change the
  final count when called twice.
- [✓] Invoked synchronously in `GoalsController#create` after `Goal` save,
  and (reasonably, beyond the letter of the spec but clearly in its spirit)
  also on `#update` when `target_date`/`event_type` actually changed —
  `backend/app/controllers/v1/goals_controller.rb:17,25`. This isn't in the
  original proposal text but closed decisions only say "síncrona en
  Goal#create", not "never on update"; `goals_spec.rb`'s new "recomputes
  phases when target_date changes" test backs it and it's the only sane
  behavior (stale phases after an edit would be worse). Flagging as a
  deliberate, defensible scope addition, not a deviation that needs
  blocking.
- [✓] `GoalSerializer` gains computed `viability` block (`status`,
  `message`, `min_weeks_required`, `weeks_available`), not persisted:
  `backend/app/serializers/goal_serializer.rb`.
- [✓] `Rules::CheckinContext` gains `current_phase`, documented inline,
  populated via the shared-factory-for-defaults pattern where needed (see
  Conventions below): `backend/app/domain/rules/checkin_context.rb`.
- [✓] `ProcessCheckin#build_context` populates `current_phase` from the
  profile's active `Goal`'s `Phase` covering today, nil-safe when there's
  no `Goal` or no `Phase` spans today: `backend/app/services/
  process_checkin.rb:49-52`.
- [✓] Taper-respects-volume rule implemented (as a context-aware cap, see
  Deviations below) with explanatory `notes_key` visible in
  `Adjustment#notes` territory: `rules.adjustments.taper_volume_capped` in
  `backend/config/locales/es.yml`.
- [✓] `target_date` must be future → 422: `Goal#target_date_must_be_future`
  (`backend/app/models/goal.rb:18-22`), covered by `goal_spec.rb`'s two new
  examples (past date, today). This is the second logged deviation (see
  below) — implemented, but see **Blockers**.
- [✓] RSpec coverage for all 3 new POROs + `AssignPhases` + request spec
  assertions on `viability`/created `Phase` rows + `process_checkin_spec`
  regression case for taper: all 5 new spec files present and read, plus
  the 5 modified spec files. Test content matches what tasks.md claims
  (18-20) — I did not re-run the suite per the task description, but
  nothing in the diff contradicts the reported 228/228 green.
- [✓] Out-of-scope items respected: no nutrition-by-phase logic, no IA, no
  manual `Phase` CRUD endpoints added (`PhasesController` untouched, still
  read-only — confirmed no diff on that file).
- [✓] Docs updated: `docs/02-datos/esquema-bd.md` (`GOAL`/`PHASE` sections
  now describe automatic calculation instead of "NUTRI-013 implementa"),
  `docs/03-api/contrato-api.md` (`viability` block documented, future-date
  422 documented, phases "se calculan automáticamente").

## Conventions
- **POROs**: `PhaseDurations`, `PhaseAssigner`, `ViabilityCheck` are all
  `module_function`-style pure Ruby under `app/domain/rules/`, no
  `ActiveRecord`/Rails constant referenced directly in their logic (they
  receive a `Goal` but only read `.event_type`/`.target_date` on it, same
  duck-typing `InjuryZoneMap` already does) — confirmed by
  `phase_assigner_spec.rb`/`viability_check_spec.rb` using
  `instance_double(Goal, ...)` rather than a real AR record, which only
  works if the PORO never touches anything beyond those two readers.
- **Data.define / shared-factory pattern**
  (`data-define-shared-factory-for-defaults.md`): `CheckinContext` gained
  `current_phase` as a new required keyword. Every call site was updated:
  `ProcessCheckin#build_context` (production call site) and both spec
  helper `context(...)` builders in `adjustment_engine_spec.rb` and
  `rule_r11_spec.rb` now pass `current_phase: nil` in their defaults hash.
  I grepped for any other `CheckinContext.new` call site that might have
  been missed — none found outside these three files. Correctly avoids the
  `ArgumentError: missing keyword` gotcha
  (`ruby-data-define-no-native-defaults.md`).
  `Rules::Adjustment` itself was **not** touched (no new field), so
  `build_adjustment`'s existing default pattern didn't need extension —
  tasks.md's plan item for "extend `build_adjustment` shared default if
  needed" correctly turned out to be a no-op once the taper rule became a
  cap in `AdjustmentEngine` rather than a standalone rule emitting its own
  `Adjustment`.
- **Pundit**: no new controller actions, no new policy needed —
  `GoalsController`/`GoalPolicy` are unchanged in shape (same
  `authorize profile, :update?, policy_class: ProfilePolicy` on create,
  `authorize goal` on update, which correctly resolves to
  `GoalPolicy#update?` since the controller action is literally `update`,
  matching `pundit-authorize-infers-action-from-controller.md` — no
  mismatch introduced here).
- **i18n**: `taper_volume_capped` and `goals.viability.insufficient_time`
  both added correctly to `es.yml` as proper i18n keys, resolved via
  `I18n.t` in the serializer (`goal_serializer.rb:17`) and presumably at
  the `Adjustment#notes` presentation layer for the taper key, consistent
  with every other rule message. **However**, see **Blockers** — the new
  `target_date_must_be_future` validation does not follow this same
  pattern and hardcodes English.
- **RSpec**: new specs read as thorough and well-targeted — in particular
  `adjustment_engine_spec.rb`'s three new taper-cap examples directly test
  the exact risk called out in the ticket (increase → capped to 0,
  R7 reduction untouched, no cap outside taper), using a throwaway stubbed
  rule class to isolate the cap mechanism from any real rule's `applies?`
  logic. `phase_assigner_spec.rb`'s "no gaps or overlaps" and "compresses...
  never extending past today" examples directly assert the two most
  fragile invariants of the backward-allocation math.

## Deviations (logged in tasks.md, reviewed here)

### 1. Context-aware taper-volume cap in `AdjustmentEngine` instead of a standalone `RuleR12`
Confirmed the reasoning holds against the actual rule set: I read every
rule R1–R11 and none emits a positive `delta_volume_pct` — R7
(`-cfg["fatigue_volume_reduction"]`) and R8 (`-0.5`) are the only two rules
that touch volume at all, and both only reduce it. `AdjustmentEngine#call`
also genuinely picks a single governing rule by priority
(`evaluate.first`), not a combinator — so a standalone `RuleR12` with
`applies?` keyed on "would increase volume" would never have anything to
intercept today (nothing to suppress), and giving it top priority to
"win" over R7/R8 during taper would be actively wrong: it would silently
override a legitimate fatigue/deload reduction with a no-op, defeating the
recovery-tier priority the engine's docstring explicitly protects
(`safety > recovery > adherence > calories > comfort`).

The chosen fix — `cap_taper_volume` as a second clamp alongside the
existing `cap_calorie`, applied to whichever adjustment the engine already
selected — is structurally identical to the pre-existing calorie-cap
mechanism and is proven by test to leave reductions untouched
("does not touch a volume reduction during taper (fatigue/deload still
apply)" — asserts `adj.rule == "R7"` and `delta_volume_pct < 0` survive
the cap). This is the correct call given the single-governing-rule
architecture; a standalone rule would have been actively worse, not just
equivalent. No concern here.

One nuance worth naming explicitly (not a blocker): the cap only fires
when the *governing* adjustment itself has `delta_volume_pct > 0`. Since
no rule today produces that, the cap is presently dead code on real
inputs — it only guards a future rule that might add one, exactly as
tasks.md states ("guards a future/uncaught case now, not something
observed firing today"). That's an honest characterization, not a gap —
flagging only so `/nova-wrap` doesn't mistake "no rule currently triggers
it" for a defect; it's by design and tested via the stubbed fake rule.

### 2. `target_date`-must-be-future validation on `Goal`
Reasonable and within scope — the original NUTRI-012 proposal said
"ampliada a fecha futura" for exactly this ticket. Implementation is
correct in the data sense (rejects past and today, matches the "ya pasada
o igual a hoy → 422" edge case from the proposal verbatim) and covered by
two new `goal_spec.rb` examples. **But the i18n problem described below
makes this deviation not fully ready as implemented.**

## Decisions
- No conflict with `goal-phase-separate-tables.md` — `Phase` rows are
  still a separate table populated via FK from `Goal`, nothing merged back
  into `Profile`/`TrainingPlan`.
- No conflict with `data-define-shared-factory-for-defaults.md` — see
  Conventions above; correctly not re-triggered since `Adjustment` itself
  didn't change shape.
- No conflict with `injury-area-closed-selector.md` — unrelated surface
  (mobile injury selector), not touched.
- No conflict with `pundit-authorize-infers-action-from-controller.md` /
  `pundit-authorize-infers-policy-from-class.md` — no new controller
  actions or `authorize` call sites were added that could hit either trap;
  existing `GoalsController`/`GoalPolicy` call sites are unchanged.
- No live decision is contradicted anywhere else in the diff.

## Risks
- **i18n hardcoding on `Goal#target_date_must_be_future`** (see Blockers) —
  the only real risk found. Everywhere else in this diff, new user-facing
  text correctly went through `es.yml` + `I18n.t`.
- Taper-volume cap is currently unreachable by any real rule (see
  Deviations §1) — not a risk to correctness, just worth remembering it's
  presently proven only by a synthetic stub, should a future `RuleR12`-like
  volume-increasing rule ever be added for real.
- `AssignPhases.new(goal).call` in `GoalsController#create` computes a
  `ViabilityCheck` result that is immediately discarded — the controller
  only uses the returned `goal` implicitly (via `GoalSerializer.call(goal)`
  right after), and `GoalSerializer` independently calls
  `Rules::ViabilityCheck.call(goal)` again itself. Not a bug (both calls
  are pure and cheap, and deterministic on the same `goal`), just a minor
  double-computation — not worth blocking on, flagged as a Suggestion.
- `README.dev.md` is a new untracked file in the working tree, unrelated
  to this ticket's scope (dev environment quick-start notes) and not
  listed in `tasks.md`'s files. Harmless but should be either committed
  separately/intentionally or left out of this ticket's commit scope at
  `/nova-wrap` time — flagged so it isn't accidentally swept into a
  NUTRI-013 commit.

## Blockers
None remaining.

### Resolved: blocker #1 (hardcoded English validation message)
Re-verified against the actual files after the fix:
- **`backend/app/models/goal.rb:21`** now reads
  `errors.add(:target_date, :not_future)` — the `message:` override is
  gone, confirmed by direct read of the file (lines 18-22).
- **`backend/config/locales/es.yml`** now has the key at the exact path
  Rails looks up for a custom symbol error on a model attribute —
  `es.activerecord.errors.models.goal.attributes.target_date.not_future:
  "debe ser una fecha futura"` (confirmed by direct read: lines 5-11).
  This path is correct per Rails' i18n lookup order for
  `errors.add(:attr, :key)`
  (`activerecord.errors.models.<model>.attributes.<attribute>.<key>`,
  which takes precedence over the generic
  `activerecord.errors.messages.<key>` fallback) — matches the exact
  structure the fix's own proposed snippet specified, and is structurally
  identical to how the sibling `presence: true` validation on the same
  attribute already resolves via `rails-i18n`.
- No other locale/model changes nearby that could conflict with this key
  path; `goal_spec.rb`'s two existing examples (past date, today) only
  assert `not_to be_valid`, so the message-text change carries no spec
  risk, consistent with the manual `rails runner` verification reported
  (Spanish full message, 228/228 green).
- Nothing else in the diff regressed — this was a single, isolated,
  mechanical fix exactly as prescribed; no other file touched.

## Suggestions
- Consider having `GoalsController#create`/`#update` use the
  `[goal, viability]` tuple `AssignPhases#call` already returns instead of
  letting `GoalSerializer` recompute `ViabilityCheck` independently —
  avoids the (harmless but slightly wasteful) duplicate computation noted
  in Risks. Not blocking; purely a minor efficiency/clarity cleanup.
- `README.dev.md` (untracked) should be deliberately included or excluded
  from whatever gets committed at `/nova-wrap` — right now it would be
  swept in by a `git add` of the working tree by accident if not reviewed
  on its own merits (it looks unrelated to NUTRI-013's scope).

## Verdict
The single blocker from the first pass (hardcoded English validation
message on `Goal#target_date_must_be_future`) is fixed correctly and
completely: `message:` override removed, i18n key added at the correct
Rails lookup path, verified manually and via the full spec suite
(228/228). No regressions found elsewhere in the diff.

✓ Ready for /nova-wrap
