# Session feedback in its own table; substitution lock copied to plan rows

**Date**: 2026-12-18

## Context
NUTRI-054: the athlete reports a session as done or skipped, with RPE and a
comment, and the coach can lock substitutions per block.

## Decision
- `session_feedbacks` (one row per user and session, no FK to the session, like
  `completions`). "Done" stays a `Completion`; a session is skipped when
  `skipped` and not completed, so completion wins without syncing two states.
- `allow_substitutions` lives on `blocks` and is **copied** to `sessions` and
  `meals` on apply/copy, keeping the snapshot rule of the calendar. Default true.

## Alternatives considered
- Columns on `completions`: a skipped session has no completion, and unmarking
  deletes the row (the comment would be lost).
- Reading the lock from `source_block_id` at substitution time: editing a block
  would change plans already assigned, and point edits could not override it.

## Consequences
- Coach replace/reapply protects completed items only: a skipped, commented
  session can be replaced and its feedback stays orphaned.
- A skipped session moved to another date stays skipped.
