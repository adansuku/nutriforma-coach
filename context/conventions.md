<!--
  context/conventions.md — house rules and patterns for this codebase.

  Loaded by nova-spec at the start of every ticket so the agent writes code
  that matches your team's style without you having to repeat yourself. List
  things that are NOT obvious from reading the code.

  Edit freely. One line per rule is fine.
-->

# Conventions

## Code style
- e.g. 2-space indent, single quotes, trailing commas
- e.g. functional components only; no class components
- e.g. no default exports

## Patterns we follow
- e.g. service layer for all DB access; controllers stay thin
- e.g. errors as values, not thrown (Result/Either)
- e.g. one component per file

## Patterns we avoid
- e.g. no global mutable state
- e.g. no `any` in TypeScript
- e.g. no inline styles

## Tests
- e.g. characterization tests before refactoring
- e.g. one assertion per test
- e.g. fixtures in `__fixtures__/`, not inline
