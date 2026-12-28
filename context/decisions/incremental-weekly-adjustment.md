# Incremental weekly adjustment, not historical accumulation

**Date**: 2026-10-25

## Decision
The next week's calorie target and training volume are calculated
incrementally on top of the previous week's plan
(`target_new = target_previous * (1 + delta_pct)`), not recalculated from
scratch with `CalorieCalculator#target` every week.

## Discarded alternative
Accumulating the full history of every past `Adjustment`'s delta across all
weeks — discarded because `AdjustmentEngine` already picks a single
governing rule per check-in (never combines several, see
`context/gotchas/adjustment-engine-picks-one-rule-not-many.md`); summing an
unbounded history of past deltas would drift without limit and is fragile
against rules that no longer apply.

## Why
Each check-in's adjustment is meant to act on *that* week only — applying it
on top of last week's already-adjusted target naturally composes week over
week without needing to replay the full history, and matches what the
mobile check-in screen already computed client-side
(`beforeKcal → afterKcal` in `checkin.tsx`) before this ticket moved it to
the backend.

## Accepted cost
No periodic recalculation from TDEE/BMR as the user's body changes over
time — the target drifts relative to deltas, not absolute metabolic state.
Accepted as expected rules-engine behavior (relative adjustment, not
absolute), out of scope to revisit here.
