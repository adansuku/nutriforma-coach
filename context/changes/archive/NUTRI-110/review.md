# Review: NUTRI-110

## Pre-review checks
- `bash novaspec/guardrails/review-checks.sh NUTRI-110 master` → EXIT 0, but it is the known false pass on macOS (`context/gotchas/review-checks-false-pass-macos.md`): BSD `awk` fails (`illegal statement`) and the declared-files check is skipped; no root `package.json`, so lint/test are skipped too.
- Verified by hand against `git diff master...HEAD --name-only`: every file in tasks.md «Files to touch» and «New files» is in the diff (`tools/screenshots/{accounts,capture,seed}.mjs`, `lib/screens.mjs`, `screens.json`, `test/screens.test.mjs`, `README.md`, `docs/manual/cliente/entrenador.md`, `docs/manual/img/cliente-*`, `docs/08-diseno/auditoria-app-2026-12.md`).
- `cd tools/screenshots && npm test` → 30/30 pass.
- `node check-manual.mjs` → «Manual check OK: 38 chapter(s), 236 image(s)», exit 0. Warnings only for the `cliente-estado-*` captures no chapter shows (expected by the closed decision) and two pre-existing `entrenador-calendario-*`.
- No code under `mobile/` or `backend/` changed (diff empty for both).

## Spec compliance
- [✓] Every route of `mobile/src/app/` is in the audit: the 28 route files (all but the two `_layout.tsx`) appear in «Rutas y capturas», with a capture or a note (`index` redirects, `+html` has no screen, `edit-profile` re-export noted, `join/[code]` → `cliente-invitacion`).
- [✓] Missing screens added to `screens.json`: `/coach-web` (`cliente-panel-web`), `+not-found` (`cliente-no-encontrada`), substitution sheet (`cliente-cambiar-ejercicio`), gym/padel/trail × Hoy/session/progress/profile (+ trail check-in), and error/loading/offline states, mobile only.
- [✓] Tool: accounts `demoGym`, `demoPadel`, `demoTrail`, `coachNotice`; seed state `{gym|padel|trail}TrainingPlanId/SessionId`; `api` field (`loading`|`error`|`offline`, client only) validated in `parseScreens`; `isApiCall`/`gatePath` helpers with node tests; README updated.
- [✓] Every finding has a severity and a ticket: 156 findings (A/B/C/T), 21 🔴 / 69 🟠 / 66 🟡, 25 → 111, 86 → 112, 45 → 113; counts match the summary table.
- [~] Every finding has a capture: all but `T12` (hand-written values across `app/` and `features/`, capture `—`). It is a code-wide finding with no single screen; acceptable, but strictly a deviation from the criterion (see Suggestions).
- [✓] Serious functional bug → new ticket with next free ID: NUTRI-118 (`tasks/NUTRI-118-app-errores-de-red-como-estado-vacio.md`), row in `tasks/README.md`, queued `after=NUTRI-110` before 111 in `factory/queue.txt`.
- [✓] `cliente-entrenador-codigo` now uses `runner` and waits for «Aún no tienes entrenador»; manual text in `docs/manual/cliente/entrenador.md` adjusted (image moved to the code section, invitation step reworded) as the closed decision says.
- [✓] `diseno-y-ux.md` links the audit; NUTRI-111/112/113 already point to it (on master).

### Spot-check of audit findings against the code (all hold)
- **B1** `plan.tsx:112-113` `.catch(() => null)` on both plans → `!hasPlan` empty card with «Generar mi plan» at `:244-254`. Holds.
- **C1** `checkin.tsx:81-105` `load()` has no try/catch; `setLoading(false)` only on success. Holds; consistent with the three check-in state captures being byte-identical (20 977 B).
- **C12** `progress.tsx:91-99` the three requests `.catch(() => null)`. Holds.
- **T1** `progress.tsx:273` and `features/plan/substitution-sheet.tsx:53` use `Modal animationType="slide"`. Holds.
- **B53** `features/hoy/hoy.ts:47-52` maps 4 session types; `backend/app/models/sport.rb:9-12` `SESSION_TYPES` has 18. Holds.
- **A45** `features/goal/goal-screen.tsx:20-32` always offers the four races; sport only reorders. Holds.
- **A2** `components/ui/tab-bar.tsx:34` is the `useSafeAreaInsets` use. Holds.
- **T4** `components/ui/chip.tsx:46-52` padding `Spacing.two` vertical + label ≈ 34 px. Plausible, holds.
- **T9** `api/client.ts` `fetch` at line 49 (cited `:50`, off by one) has no timeout/AbortController. Holds.

## Conventions
- Code and comments in English, docs in Spanish, i18n not affected (tooling only). Style matches the surrounding tool code.
- Nit: `tools/screenshots/lib/screens.mjs:16` comment line is much longer than its neighbours (not wrapped).
- No dead code or stray logs.

## Decisions
- No conflicts. `light-only-theme-mvp1` is respected (audit measures against the light system only). No new decision needed (proposal says so; agreed).

## Risks
- `fakeApi` (`tools/screenshots/capture.mjs:71-86`): reviewed for bugs, none blocking.
  - Route is registered before `goto` and removed in `finally` with `unrouteAll({ behavior: 'ignoreErrors' })`, so shared per-account contexts get the real API on the next screen. Correct.
  - `loading` leaves the route unhandled (`return undefined`): the request hangs until the next `goto` navigates away; `ignoreErrors` avoids waiting on it. Correct, and `settle` skips `networkidle` for it.
  - Cross-origin fulfil (`:8090` → `:5002`): Playwright 1.66 adds CORS headers to fulfilled responses, and the captures show the expected 500 states, so the faked 500 reaches the app as a 500 (not as a CORS failure).
  - Fragility (not a bug today): the «first call to each gate path passes» rule assumes the session gate hits `/v1/users/me` and `/v1/profiles/me` once per load. If a later change makes the gate call one of them twice before the screen renders (a second hook, StrictMode double effect), the state screens would show the gate's failure instead of the screen's. Worth a line in the README if it ever shows.
  - `isApiCall` compares the origin to `API_BASE`; if the web app ever resolves the API on another host (e.g. `127.0.0.1` vs `localhost`, see `api-base-hosturi-over-platform`), nothing is faked and the «state» captures silently show the normal screen. A `waitFor` on state captures would catch it; optional.
- `seed.mjs` `ensureSportSessions()` throws if the `demo:seed` clients do not exist, so a full `run.sh` now needs `demo:seed`. It already did (`runner`, `demoOwner`), so no new dependency in practice.
- Safety net from tasks.md (docs + dev tooling only, `git revert`) holds: nothing in product code, no DB changes.

## Blockers
- None.

## Suggestions
- `T12`: either cite a representative capture (e.g. `cliente-lesiones`) or mark it «(código)» like the other code-only findings, so the «every finding has a capture» criterion holds literally.
- `T9`: cite `api/client.ts:49` (the `fetch` line) instead of `:50`.
- Wrap the long comment at `tools/screenshots/lib/screens.mjs:16`.

## Verdict
✓ Ready for /nova-wrap
