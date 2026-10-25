# Plan + tasks: NUTRI-013

## Strategy
Follow the existing `Rules::` PORO pattern exactly (`InjuryZoneMap` for the
provisional table, `AdjustmentEngine`/`CheckinRules::Base` for the new taper
rule). Build bottom-up: provisional data table → PhaseAssigner →
ViabilityCheck → AssignPhases service → wire into GoalsController →
CheckinContext/taper rule → serializer → specs throughout.

## Files to touch
- `backend/app/serializers/goal_serializer.rb`: add `viability` block.
- `backend/app/controllers/v1/goals_controller.rb`: call `AssignPhases`
  after `Goal` creation, return the result.
- `backend/app/domain/rules/checkin_context.rb`: add `current_phase` field.
- `backend/app/domain/rules/checkin_rules/base.rb`: extend `build_adjustment`
  shared default if the new rule needs a field other rules don't set.
- `backend/app/domain/rules/adjustment_engine.rb`: register `RuleR12` in
  `RULES`, above the volume-increasing rules it must suppress.
- `backend/app/services/process_checkin.rb`: populate `current_phase` in
  `build_context` from the profile's active `Goal`/`Phase`.
- `backend/config/rules_engine.yml`: add a `phases:` section if any tunable
  (e.g. default fallback split) belongs there rather than hardcoded in the
  PROVISIONAL table.

## New files
- `backend/app/domain/rules/phase_durations.rb`: PROVISIONAL frozen table,
  `event_type => { min_weeks:, base_pct:, build_pct:, peak_pct:, taper_pct: }`
  + generic fallback entry, `module_function` lookup (mirrors
  `InjuryZoneMap`).
- `backend/app/domain/rules/phase_assigner.rb`: PORO, `.call(goal)` → array
  of `Phase` attribute hashes (not persisted) spanning
  `Date.current..goal.target_date`, backward from `target_date`, using
  `PhaseDurations` percentages.
- `backend/app/domain/rules/viability_check.rb`: PORO, `.call(goal)` →
  simple result object/hash (`status:, message:, min_weeks_required:,
  weeks_available:`).
- `backend/app/services/assign_phases.rb`: orchestrates `PhaseAssigner` +
  `ViabilityCheck`, persists `Phase` records in a transaction (mirrors
  `ProcessCheckin`'s AR↔domain bridge shape), returns `[goal, viability]`.
- `backend/app/domain/rules/checkin_rules/rule_r12.rb`: new rule, priority
  placed with the other recovery-tier rules (above calorie/comfort rules),
  `applies?` when `ctx.current_phase == "taper"` and the matching adjustment
  would increase volume; suppresses it (`delta_volume_pct: 0.0`, explanatory
  `notes_key`).
- `backend/spec/domain/rules/phase_durations_spec.rb`
- `backend/spec/domain/rules/phase_assigner_spec.rb`
- `backend/spec/domain/rules/viability_check_spec.rb`
- `backend/spec/services/assign_phases_spec.rb`
- `backend/spec/domain/rules/checkin_rules/rule_r12_spec.rb`
- Update `backend/spec/requests/v1/goals_spec.rb`: assert `viability` block
  and created `Phase` rows on `POST /v1/profiles/goals`.
- Update `backend/spec/services/process_checkin_spec.rb` (or equivalent): a
  check-in during an active taper phase does not increase volume.

## Safety net
- Reversibility: no new migrations in this ticket — if `AssignPhases` needs
  rollback, revert the service call in `GoalsController#create` and `Goal`
  creation still works exactly as NUTRI-012 left it (phases just stay empty).
- What can break: `GoalsController#create`'s response shape changes (adds
  `viability`) — check nothing in mobile/contrato-api.md relies on the old
  shape being exhaustive (it's additive, so should be safe). `CheckinContext`
  gains a field — every existing call site that builds it (just
  `ProcessCheckin`) must pass `current_phase` (nil-safe) or it raises
  (`Data.define` has no defaults — see gotcha).
- Rollback plan: revert the `AssignPhases` call in the controller and the
  `RuleR12` registration in `AdjustmentEngine::RULES`; both are additive
  single-line wiring points, trivial to back out independently.

## Characterization tests (or verification)
Before modifying existing code:
- [ ] Confirm current `POST /v1/profiles/goals` response shape via existing
  `goals_spec.rb` (no `viability` key yet) — baseline before adding it.
- [ ] Confirm `ProcessCheckin#build_context` currently builds
  `CheckinContext` with no `current_phase` — baseline before adding the
  field (will raise once added if any call site is missed).

## Tasks (15–60 min)
- [x] 1. Write `Rules::PhaseDurations` with PROVISIONAL table + fallback —
  `backend/app/domain/rules/phase_durations.rb`
- [x] 2. Unit spec for `PhaseDurations` (known event_type, unknown →
  fallback) — `backend/spec/domain/rules/phase_durations_spec.rb`
- [x] 3. Write `Rules::PhaseAssigner.call(goal)` — `backend/app/domain/rules/phase_assigner.rb`
- [x] 4. Unit spec for `PhaseAssigner` (4 phases, backward from
  `target_date`, no gaps/overlaps, respects percentages) —
  `backend/spec/domain/rules/phase_assigner_spec.rb`
- [x] 5. Write `Rules::ViabilityCheck.call(goal)` — `backend/app/domain/rules/viability_check.rb`
- [x] 6. Unit spec for `ViabilityCheck` (ok case, warning case, unknown
  event_type fallback) — `backend/spec/domain/rules/viability_check_spec.rb`
- [x] 7. Write `Services::AssignPhases` (transaction, persists `Phase` rows,
  returns `[goal, viability]`) — `backend/app/services/assign_phases.rb`
- [x] 8. Spec for `AssignPhases` (persists correct `Phase` count/dates,
  rolls back on failure) — `backend/spec/services/assign_phases_spec.rb`
- [x] 9. Wire `AssignPhases` into `GoalsController#create` —
  `backend/app/controllers/v1/goals_controller.rb`
- [x] 10. Add `viability` block to `GoalSerializer` —
  `backend/app/serializers/goal_serializer.rb`
- [x] 11. Update `goals_spec.rb` to assert `viability` + created `Phase`
  rows on creation — `backend/spec/requests/v1/goals_spec.rb`
- [x] 12. Add `current_phase` to `Rules::CheckinContext` —
  `backend/app/domain/rules/checkin_context.rb`
- [x] 13. Populate `current_phase` in `ProcessCheckin#build_context` from
  the profile's active `Goal`/`Phase` (nil-safe) —
  `backend/app/services/process_checkin.rb`
- [x] 14-16. **Design deviation from the original plan** (see tasks.md
  Strategy note below): no existing rule R1-R10 ever emits a positive
  `delta_volume_pct` — only R7/R8 reduce it, nothing increases it, and
  `AdjustmentEngine` picks one *governing* rule by priority rather than
  combining rules, so a standalone `RuleR12` would either never fire
  (nothing to suppress) or — if given top priority — would wrongly override
  legitimate volume reductions like R7/R8 during a taper. Implemented
  instead as a context-aware cap inside `AdjustmentEngine#cap`, the same
  mechanism already used for `max_calorie_adjust_pct`: clamps any
  `delta_volume_pct > 0` to `0.0` whenever `ctx.current_phase == "taper"`,
  leaving reductions (fatigue/deload) untouched. Guards a future/uncaught
  case now, not something observed firing today — documented inline in
  `adjustment_engine.rb`. — `backend/app/domain/rules/adjustment_engine.rb`,
  `backend/config/locales/es.yml` (`rules.adjustments.taper_volume_capped`)
- [x] 16b. Unit specs for the taper volume cap (increase → capped to 0,
  reduction untouched, no cap outside taper) —
  `backend/spec/domain/rules/adjustment_engine_spec.rb`
- [x] 17. Update `process_checkin_spec.rb` with a taper-respects-phase
  regression case (current_phase resolved from the active Goal's Phase
  covering today; nil when no Goal) — `backend/spec/services/process_checkin_spec.rb`
- [x] 18. Add i18n key(s) for the new rule's `notes_key` (Spanish default
  locale) — `backend/config/locales/es.yml` (done alongside tasks 14-16 and
  the viability message; `en.yml` is the unmaintained Rails stub, no
  `rules.*`/`goals.*` keys exist there for any prior rule either — not a
  regression introduced by this ticket)
- [x] 19. Update `docs/03-api/contrato-api.md` and `docs/02-datos/esquema-bd.md`
  — document the `viability` block and that PHASE is now auto-calculated.
- [x] 20. Run full suite (RSpec, RuboCop, Brakeman, bundler-audit) and fix
  any fallout. RSpec 228/228 green (90.39% coverage), RuboCop clean,
  Brakeman clean (only the pre-existing Rails 8.0.5.1 EOL warning).
  bundler-audit found a new unrelated advisory (`crass` 1.0.7, CSS
  sanitizer bypass, GHSA-pq4g-8rxf-4g29) from an advisory-db update — not
  introduced by this ticket, out of scope here; flagged to the user
  separately rather than fixed inline.
