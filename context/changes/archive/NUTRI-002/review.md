# Review: NUTRI-002 (round 2 — re-review after blocker fix)

Round 1 found 1 blocker: closed decision #4 (3-consecutive-weeks-with-active-Injury →
derivación flag, derived at read time from Checkin history) was never implemented — R11's
message unconditionally suggested seeing a professional from the first trigger. This round
verifies the claimed fix (see "Review round 1" section of `tasks.md`) against the actual code,
not the tasks.md narrative.

## Pre-review checks
- Branch `feature/NUTRI-002-regla-r11-lesion` vs `master`, current diff plus new files since
  round 1 read in full: `checkin_context.rb`, `checkin_rules/rule_r11.rb`, `process_checkin.rb`,
  `rules_engine.yml`, `es.yml`, `spec/services/process_checkin_spec.rb`,
  `spec/domain/rules/checkin_rules/rule_r11_spec.rb`.
- Everything reviewed and passed in round 1 (R1-R10 migration, `InjuryZoneMap`, priority
  ordering, `excluded_muscle_groups` propagation) is untouched by this round's diff — confirmed
  by `git diff master -- backend/app/domain/rules/adjustment_engine.rb
  backend/app/domain/rules/checkin_rules/rule_r11.rb`: only `notes_key` selection logic was
  added to R11; `priority`, `applies?`, and `RULES` ordering are byte-identical to round 1.

## Spec compliance
- **`weeks_injury_persisting` traced end to end and is correct.** `ProcessCheckin` (lines 58-66):
  `oldest_injury_at = injuries.minimum(:created_at)`, then counts
  `@user.checkins.where(id: checkin.id).or(@user.checkins.where("created_at >= ?", oldest_injury_at))`.
  Traced the escalation spec's math by hand (`process_checkin_spec.rb:23-34`): injury backdated
  to 4 weeks ago *before* any checkin is submitted, so every `submit` call sees the same
  `oldest_injury_at`. `submit(1)` → count=1 (only itself, created "now" ≥ 4w ago) → then
  backdated to 3w ago. `submit(2)` → checkin(1)=3w ago and checkin(2)=now both qualify → count=2
  → backdated to 2w ago. `submit(3)` → all three (3w, 2w, now) qualify → count=3, meets the
  threshold of 3 → escalates. Mathematically consistent, not a coincidence of the fixture.
- **Brand-new-injury edge case (should return 1) confirmed**, both by inspection and by test:
  `process_checkin_spec.rb:14-21` creates an injury then immediately submits with no prior
  checkins; the current checkin's `created_at` (set inside the same transaction, moments after
  the injury) is `>= oldest_injury_at`, so it counts itself → 1, below threshold 3 → base
  message. Matches the expected 1-not-0 semantics (count includes the current checkin, not just
  "prior" ones — correct per the fix description "including the current checkin").
- **Multiple-injuries-different-dates edge case (should use the OLDEST): logic confirmed
  correct by inspection, but genuinely untested.** `injuries.minimum(:created_at)` unambiguously
  picks the oldest injury's timestamp regardless of how many injuries exist or their order, so
  the implementation is right. However neither `process_checkin_spec.rb` nor
  `rule_r11_spec.rb` (which tests `RuleR11` directly against a hand-built context, not through
  `ProcessCheckin`) has a case with 2+ `Injury` records at different `created_at`. Non-blocking
  gap — the one-line `.minimum` is simple enough to trust by reading — but worth a note.
- **`RuleR11#persistent?` reads the config threshold correctly.** `cfg` is
  `config.section("checkin")` (a string-keyed hash per `Config#section`/`#get`), so
  `cfg["injury_persistence_weeks"]` correctly resolves to `3` from `rules_engine.yml:77`
  (commented PROVISIONAL, consistent with the rest of the file's convention). Threshold compared
  with `>=`, matching "escalates at the threshold and stays escalated beyond it" — confirmed by
  `rule_r11_spec.rb:42-55` (2 → base, 3 → persistent, 6 → still persistent).
- **Priority/`applies?` unchanged.** `RuleR11.priority == 1`, still lower than R7 (11) and R8
  (12); `applies?` is still `ctx.injured_muscle_groups.present?`, untouched by this round.
  Explicit assertions still present at `rule_r11_spec.rb:58-63`.
- **`process_checkin_spec.rb` genuinely exercises the DB-backed logic, not mocks.** All three
  tests go through the real `ProcessCheckin.new(user, params).call`, real `Injury`/`Checkin` AR
  records, real `created_at` backdating via `update!`, and assert against `I18n.t(...)` for both
  keys. This is also the first spec of `ProcessCheckin` itself (previously untested as a service
  — round 1 only tested the pure `Rules::` layer), which is a net-positive coverage addition
  beyond just closing the blocker.
- **Regression risk to R1-R10 / R11 base case: none found.** Full suite green (twice, see
  below). `adjustment_engine_spec.rb`'s `context` helper defaults
  `injured_muscle_groups: [], weeks_injury_persisting: 0` (line 13), so none of the R1-R10 or
  R11-vs-R7/R8/R1 coexistence tests from round 1 are affected by the new field.
- **r11 message rewording (risk b from round 1) applied as suggested.** `r11` now reads "en tu
  próximo plan quitaremos..." (future tense) instead of "quitamos" (present/implied-done),
  closing the message-vs-reality gap flagged in round 1's Risk (b) about plan regen not being
  automatic. Reads naturally in Spanish and matches the "diagnóstico breve: acción" register of
  r1-r10. `r11_persistent` is also natural Spanish and on-tone; one very minor internal
  tense wobble ("seguimos evitando" present tense sitting next to "en tu próximo plan" future
  framing) but it doesn't read as wrong or confusing — not worth blocking on.

## Conventions
- `frozen_string_literal: true` present; style matches existing `Rules::` modules.
- RuboCop: 174 files, 0 offenses (was 173 in round 1 — +1 file for the new spec).
- `rules_engine.yml`'s new `injury_persistence_weeks` key follows the file's existing
  convention: inline comment, marked PROVISIONAL, placed in the `checkin:` section alongside
  the other rule thresholds.

## Decisions
- No contradiction of any live decision in `context/decisions/*.md`.
- Closed decision #4 in `proposal.md` ("se deriva en caliente a partir del historial de
  Checkins con Injury activa, no se persiste como estado aparte") is now genuinely implemented:
  no new column, computed at read time in `ProcessCheckin#weeks_injury_persisting`, exactly as
  decided.
- The two non-blocking items from round 1 remain open, as expected (both were suggestions, not
  blockers):
  - **Risk (d)** (Spanish-only `InjuryZoneMap` keys vs. English factory default, no
    logging/observability on an unmapped `area`) — confirmed still unaddressed. Re-read
    `injury_zone_map.rb`: no `Rails.logger` call, no metric, `for_area`/`for_areas` still
    silently return `[]` for anything outside the 10 Spanish keys. Still fine to leave open —
    it's a safety-adjacent observability gap, not a functional bug, and was flagged as a
    suggestion, not a blocker.
  - **`context/decisions/` entry for the `Data.define`-no-defaults pattern** — confirmed no new
    file was added under `context/decisions/` (still only: `README.md`,
    `api-base-hosturi-over-platform.md`, `clinical-logic-single-source-of-truth.md`,
    `e2e-specs-against-real-seed.md`, `lint-debt-fix-dont-silence.md`,
    `navigation-gate-fail-open.md`, `archived/`). Still fine to leave open — suggestion, not
    blocker.

## Risks
**(a) Full verification run** (executed directly, twice, not trusted from tasks.md):
- Run 1: `bin/dev exec web bash -c "RAILS_ENV=test bundle exec rspec"` → **123 examples, 0
  failures**. Line coverage 85.24% (924/1084).
- Run 2 (immediately after, checking for flakiness/state leaks per the NUTRI-007 precedent):
  **123 examples, 0 failures** again, identical coverage. No flakiness observed.
- `bin/dev exec web bash -c "bundle exec rubocop --no-server"` → **174 files inspected, no
  offenses detected**.
- `bin/dev exec web bash -c "bundle exec brakeman --no-pager -q"` → **0 security warnings**, 0
  errors.
- All match tasks.md's round-2 claims (123/123, 174 files, 0 warnings) exactly.

**(b) [round 1, addressed]** Message-vs-reality gap on the r11 copy — closed by the future-tense
reword described above. No longer a live risk.

**(c) [round 1 blocker, now resolved]** "Persists 3+ weeks → derivación" is now a real computed
check (`weeks_injury_persisting` + `injury_persistence_weeks` threshold), not a permanently-on
sentence. Verified correct by tracing the query and the escalation spec's timeline by hand (see
Spec compliance above). This closes the blocker from round 1.

**(d) [round 1, unaddressed, unchanged]** `InjuryZoneMap` Spanish-only keys / no observability
on unmapped `area` — still open, still non-blocking (see Decisions above).

**(new, minor) Multiple-active-injuries scenario is untested.** `weeks_injury_persisting`'s
"use the oldest injury" behavior is correct by inspection but has no spec coverage for the
2+-injuries-different-dates case. Low risk given the one-line implementation, but flagged as a
suggestion for completeness (the ticket's `injured_muscle_groups` union-of-all-injuries case
*is* tested via `InjuryZoneMap.for_areas`, just not the persistence-timing angle across
multiple injuries).

## Blockers
None. The round-1 blocker is genuinely resolved: the code implements the exact mechanism the
proposal closed ("se deriva en caliente a partir del historial de Checkins con Injury activa"),
verified by tracing the actual query and by hand-checking the escalation test's timeline, not
just by reading tasks.md's claim. Full suite green twice, RuboCop clean, Brakeman clean.

## Suggestions
1. Add a spec case (either in `process_checkin_spec.rb` or `rule_r11_spec.rb`-adjacent) for a
   user with 2+ active injuries at different `created_at` timestamps, asserting the *oldest*
   one drives `weeks_injury_persisting`. Low effort, closes the one remaining untested edge
   case named in this round's review scope.
2. (carried from round 1, still open) Add a `Rails.logger.warn`/similar in
   `InjuryZoneMap.for_area` when `area` is present but unmapped, so an English/typo'd `area`
   doesn't silently produce zero exclusion in production with no visibility. Still non-blocking,
   still worth doing given this is a safety-adjacent rule.
3. (carried from round 1, still open) Write a short `context/decisions/` entry for the
   `Data.define`-has-no-defaults / shared-factory-method pattern (`Base#build_adjustment`) so
   R12+ and future `Adjustment`/`CheckinContext` fields follow the same approach.
4. (carried from round 1, still open) Consider validating/normalizing `Injury.area` against a
   closed set now that two consumers (`InjuryZoneMap` for exclusion, and now
   `weeks_injury_persisting`'s indirect dependency on `Injury` existing at all) depend on it;
   still out of scope for this ticket per NUTRI-008/mobile UI boundaries.
5. Minor copy nit: `r11_persistent`'s "seguimos evitando" (present tense) sits slightly oddly
   next to "en tu próximo plan" (future framing) in the same sentence. Reads fine, not worth a
   round-3 fix on its own — bundle with any future copy pass if one happens.

## Verdict
✓ Ready for /nova-wrap
