# AI block generation: one structured plan over library ids, validated and scaled by the backend

**Date**: 2026-12-18

## Decision
Blocks (training session / week / program, nutrition day / week) are generated
by the same `Ai::RunGeneration` pipeline as items (NUTRI-055), with a block
kind in `ai_generations.kind` (NUTRI-056).

- **One structured plan with references.** The model returns a single JSON
  document: `new_exercises` / `new_recipes` (only if missing, max 5), reusable
  `sessions` or `days`, `weeks` of `slots` and `program` (a list of week refs).
  Rows point to **ids of published library candidates** given in the prompt (or
  to a `new_*` ref). The model never writes free exercises or recipes inside a
  block.
- **Composition by reference.** The saved tree mirrors manual blocks: weeks and
  programs reference sessions/days, so one session is shared by several weeks.
  `Ai::SaveBlockPlan` builds it through `Blocks::SaveBlock.create(source: "ai")`.
- **Hard rules vs warnings.** Rows that break a safety rule are **dropped** and
  logged in `rejected` (unknown item, excluded muscle group (R11), forbidden
  allergen, off-diet, prescription out of range, red line); the generation is
  `partial`. Structural damage (empty root, a session/day left with no rows, a
  week with no slots, `program` length different from the requested weeks,
  unknown refs) makes the generation **fail** with `invalid_output`. Plan-quality
  rules are **warnings** (`volume_jump`, `sets_above_level`,
  `days_per_week_mismatch`, `kcal_off_target`) stored in `ai_generations.warnings`
  and shown as «Revisar»; the draft is saved anyway.
- **kcal scaled by the backend.** After validation each day is scaled with
  `Nutrition::ScaleServings` to the target; the model never does arithmetic.
- **One transaction.** New items, sessions/days, weeks and root are saved
  together as `draft`; any `RecordInvalid` rolls back and fails the generation.
- **Model.** `AI_BLOCK_MODEL` (default `claude-sonnet-5-5`, provisional) for
  block kinds; items keep `AI_MODEL` (`Ai::Config.model_for(kind)`).
- **Client facts.** An optional client contributes injuries, allergies, diet,
  kcal and profile defaults; the name/email are never sent.

## Alternatives considered
- **Free-form blocks written by the model** (exercises and recipes inline).
  Duplicates the library, skips the allergen/injury/macro checks and gives the
  coach items to audit one by one. Discarded.
- **Failing the whole generation on any broken rule.** A single bad row would
  waste a large call (the expensive model) and the coach would get nothing.
  Discarded for row-level rules; kept for structural damage.
- **Only warning on safety rules (injury, allergen).** A draft with a loaded
  injured knee or an allergen is a risk if reviewed in a hurry. Discarded:
  safety rules are never soft.
- **Letting the model hit the kcal target.** Models get the sums wrong; scaling
  in the backend makes the target reproducible and testable.
- **Saving block by block (no transaction).** Leaves orphan sessions or weeks
  after a failure. Discarded.
- **Copying sessions into every week.** Breaks the manual blocks' model (editing
  a session updates every week) and bloats the tree. Discarded.

## Consequences
- The quality of a plan is bounded by the published library (candidates are
  capped at 200 exercises / 150 recipes); a thin library gives thin plans and a
  few new items.
- Coaches always get an editable draft with `source: "ai"`; nothing reaches
  clients until they review and publish it (the assistant role fits: drafts).
- Soft-rule thresholds, the limits (12 sessions, 6 distinct weeks, 12 rows) and
  the model are provisional and need review against a real-key run.
- Tests run on `Ai::FakeClient` (`FakeBlockPlan`); the real model has not been
  exercised yet.
