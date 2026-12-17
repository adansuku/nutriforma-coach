# Review: NUTRI-107

## Pre-review checks
- `review-checks.sh NUTRI-107 master` exits 0, but its declared-files check did not run: `awk` fails on macOS (`context/gotchas/review-checks-false-pass-macos.md`). Checked by hand: every file in `tasks.md` is in the diff.
- Lint and tests: not run by the script (no root `package.json`). Gates reported as passed by the caller (RSpec, RuboCop, Brakeman, mobile typecheck/lint/Jest/export); not rerun.

## Spec compliance
- [✓] Engine runs show warmup, main set, cooldown and intensity, different for easy and quality runs.
- [✓] `guide` only for `origin: engine`, `run`/`run_quality`, no exercises; `null` otherwise. Computed on read, no migration.
- [✓] Level falls back to beginner; phase taken from the active goal at the session date; no phase uses `default`.
- [✓] Blocks sum to `duration_minutes` and stay positive (exhaustive spec, 10-180 min).
- [✓] No «—» tiles, duration shown once, session name is the title in Hoy.
- [✓] Empty message only when there is no guide, notes or exercises.
- [✓] Values marked provisional (`rules_engine.yml`, `motor-reglas.md` §4.1.1 and §5); texts via i18n es/en.
- Note: sessions under 10 minutes get no guide. The proposal asks for proportional blocks on very short sessions; the threshold is documented in the contract and the engine doc.

## Conventions
- No blocking issues. PORO has no Rails dependencies; serializer owns the wording.
- Nit: private method `format` in `run_session_guide.rb:52` shadows `Kernel#format`.
- Nit: `run_session_guide.rb` (123 lines) is above the ~83-line ceiling in `context/conventions.md`; `IntervalSet` could be its own file.

## Decisions
- No conflicts.
- `phase_type_on` (`run_session_guide_serializer.rb:47-49`) repeats the rule of `ProcessCheckin#current_phase`. In the spirit of `clinical-logic-single-source-of-truth`, worth extracting later.

## Risks
- The guide ignores the check-in: R7 (fatigue) and R8 (deload) only scale strength sets, not run sessions, so a deload or fatigue week still prescribes full Z4 intervals. Active injuries (R11) do not soften runs either. The behaviour of the plan is unchanged, but the app now states the hard prescription explicitly. Outside this ticket's scope.
- The app receives `provisional: true` but does not show it; the manual carries the general-guidance warning. Not required by the spec.
- Safety net: revert of the PR, no DB changes. Session payload change is additive.

## Blockers
- None.

## Suggestions
- Add to `motor-reglas.md` §5 point 11 the question of how deload, fatigue and active injuries should change run sessions, and consider a follow-up ticket.
- `docs/03-api/contrato-api.md`, `guide` example: 10/28/7 is not what the engine produces (a 45 min session gives 10/27/8).
- `/nova-wrap`: update the `tasks/README.md` row and move the ticket to `tasks/done/`.

## Verdict
✓ Ready for /nova-wrap
