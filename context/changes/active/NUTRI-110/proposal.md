# NUTRI-110: App design and usability audit with screenshots

## Story
As the product owner, I want a measured list of the gaps between the athlete app and the light visual system v2, so that NUTRI-111, 112 and 113 fix them screen by screen.

## Goal
Every route of `mobile/src/app/` has a current 390 px capture and a row in `docs/08-diseno/auditoria-app-2026-12.md`, with each finding graded and assigned.

## Scope
### In scope
- Regenerate every `cliente-*` capture (`tools/screenshots/run.sh --only …`).
- Add the missing screens to `screens.json`: `/coach-web`, `+not-found`, the substitution sheet, three demo clients of NUTRI-115 (gym, padel, trail: Hoy, session, progress, profile) and the loading / error / offline states of every screen with data (mobile only).
- Screenshot tool: client accounts `demoGym`, `demoPadel`, `demoTrail` and `coach` (Marta Vidal, for `/coach-web`); seed state `{gym|padel|trail}TrainingPlanId/SessionId`; new screen field `api` (`loading` | `error` | `offline`) that fakes the API answer for every `/v1` call except the session gate (`/v1/users/me`, `/v1/profiles/me`, `/v1/auth/*`); node tests.
- Audit (code + captures) against `diseno-y-ux.md` §Sistema visual claro and `sistema-visual.md`: structure and navigation, visual coherence, states, usability, multisport, motion and accessibility.
- `docs/08-diseno/auditoria-app-2026-12.md`: one table per screen (finding · capture · 🔴/🟠/🟡 · 111/112/113), design-system gaps proposed for 112, functional bugs marked «fuera de alcance».

### Out of scope
- Changing screen code (NUTRI-111–113), a new visual direction, the `/admin` backoffice.

## Closed decisions
- State and sport captures live in `screens.json` and `docs/manual/img/` like the rest (one tool, one folder); a capture no chapter shows is only a warning in `check-manual`.
- State captures are mobile only (390 px); sport captures too.
- `loading` holds the API calls unanswered and captures after a fixed wait; `error` answers 500 `{ "error": … }`; `offline` aborts the request (`internetdisconnected`).
- `cliente-entrenador-codigo` uses the standalone demo athlete (`runner`, no coach): Laura Martín is already a client in the dev DB. No pending invitation shows: the manual text changes accordingly.
- Large system text and screen readers cannot be captured on web: they are judged from the code (fixed heights, `numberOfLines`, `accessibilityLabel`).
- New tickets only for serious functional bugs, with the next free ID.

## Expected behavior
- Normal: `run.sh --only <cliente-*>` writes every image; `check-manual` passes.
- Edge: a route without a screen of its own (`index` redirects, `+html`, `join/[code]` → `cliente-invitacion`, `edit-profile` re-export) gets a note in the audit.
- Failure: a capture that cannot be produced from the dev data is listed in the audit with the reason.

## Success criteria
- Every route of `mobile/src/app/` is in the audit, with a capture or a note.
- Every finding has a capture, a severity and a ticket (111, 112 or 113).
- `tools/screenshots` `npm test` and `node check-manual.mjs` green.

## Architectural impact
- Affected services: mobile (read only), tools/screenshots.
- Referenced decisions: light-only-theme-mvp1.
- Requires a new decision?: no

## Risks
- Dev-DB data drift breaks captures: document the cause, don't touch rows created by others.
- Audit findings biased by web rendering: native-only aspects judged from code and flagged as such.
