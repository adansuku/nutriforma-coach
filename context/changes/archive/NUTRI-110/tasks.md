# Plan + tasks: NUTRI-110

## Strategy
Extend the screenshot tool (accounts, sport sessions, faked API states), capture every client screen at 390 px, audit code and captures in three groups in parallel, then consolidate the audit document and the docs.

## Files to touch
- `tools/screenshots/accounts.mjs`: demo client accounts (gym, padel, trail).
- `tools/screenshots/lib/screens.mjs`: `api` field, client accounts, fault target helper.
- `tools/screenshots/capture.mjs`: fake API states.
- `tools/screenshots/seed.mjs`: sport session ids in the state.
- `tools/screenshots/screens.json`: missing routes, sports, states.
- `tools/screenshots/test/screens.test.mjs`: tests for the new field and helper.
- `tools/screenshots/README.md`: new field, accounts and placeholders.
- `docs/manual/cliente/entrenador.md`: code capture without pending invitations.
- `docs/manual/img/`: regenerated `cliente-*`.

## New files
- `docs/08-diseno/auditoria-app-2026-12.md`: the audit.

## Safety net
- Reversibility: docs and dev tooling only; revert the commit.
- What can break: `check-manual` (stale or missing images), the manual CI.
- Rollback plan: `git revert`.

## Characterization tests (or verification)
- [x] Run the current `cliente-*` captures before changing the tool (1 failure: `cliente-entrenador-codigo`, data).

## Tasks (15–60 min)
- [x] 1. Tool: accounts, seed state of sport sessions, `api` field + tests, README — `tools/screenshots/*`
- [x] 2. screens.json: missing routes, sport and state captures; capture every `cliente-*` at 390 px — `tools/screenshots/screens.json`, `docs/manual/img/`
- [x] 3. Audit by screen groups (code + captures) — findings
- [x] 4. Write `docs/08-diseno/auditoria-app-2026-12.md`; manual text for `cliente-entrenador-codigo`; `check-manual` green
- [x] 5. Docs: link the audit from `diseno-y-ux.md`, tickets 111–113 point to it; new tickets for serious functional bugs
