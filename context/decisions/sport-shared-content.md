# Content shared between sports: a one-way map in code (`Sport.content_keys`)

**Date**: 2026-12-19

## Decision
`gym` (NUTRI-115) has no exercises or templates of its own: `Sport::SHARED_CONTENT`
(`{ "gym" => ["strength"] }`) says which sports' rows also serve it, and
`Sport.content_keys(key)` (own key first) is what **every filter by sport** of
exercises or blocks uses: `ExercisesQuery`, `Library::ExercisesQuery`,
`BlocksQuery`, `Ai::CandidateExercises`, the staff catalog filter and its image
batches; also `Calendar::BlockChecks`, so a strength block on a gym client gives
no «other sport» warning. It is one way: filtering by strength never brings gym
rows. An unknown key is only itself, so it still matches nothing.

## Alternatives considered
- **Duplicate the strength rows under `gym`**: two copies of every exercise and
  template to validate and keep in sync, and duplicates in unfiltered lists.
- **Several sports per row** (`sports string[]`): the general solution, but it
  changes the schema, the API contract, every form and the metrics validation
  (which hangs from one sport) for a single pair of sports.
- **Rename `strength` to gym**: keys are never renamed (profiles store them) and
  powerlifting-style strength is still its own sport.
- **A column in `sports`**: a migration for one pair; move it there if staff ever
  needs to edit it.

## Accepted cost
- A new filter by sport must use `Sport.content_keys`, not `where(sport: key)`.
- With the gym filter, items still read «Fuerza» as their sport.
- The engine plans gym exactly like strength (PROVISIONAL,
  `docs/05-reglas/motor-reglas.md` §5, point 14).
