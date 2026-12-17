# Review: NUTRI-105

Base: `master`. Committed diff reviewed (only `context/changes/active/NUTRI-105/` is untracked).

## Pre-review checks
- `review-checks.sh NUTRI-105 master`: diff non-empty. The declared-files check was skipped (`tasks.md` has no
  "Files to touch" section) and the root has no lint/test scripts. The script also prints `awk: syntax error`
  (bug in the guardrail, not in this change).
- Run in `mobile/`: `tsc --noEmit` OK, `npm run lint` OK, `npm run test:ci` 52 suites / 373 tests OK, web export
  OK (to a temporary directory) with `lang="es"` and per-screen `<title>` in the HTML.
- Backend (reported by the orchestrator, not re-run): RSpec 3268/0, RuboCop and Brakeman clean.

## Spec compliance
- [✓] Back from hidden screens returns to the previous one (`backBehavior="history"`, Perfil/Hoy fallback), tested with the real navigator. Android hardware back was not tried on a device.
- [✓] Enter moves to the next field and submits from the password field; double submit blocked.
- [✓] Password placeholder removed.
- [✓] Web `lang="es"` and title per screen, also in the static export.
- [✓] Check-in labels agree with their questions, in i18n; API values unchanged.
- [✓] `viewer_relation` own/member/null; app shows a message and no accept button on both entry points; accept rejects (422, covered by request spec).
- Additions beyond the proposal, small and related: localized `+not-found` screen, sitemap disabled, "Editar perfil" header, digestive-scale labels moved to i18n, "Invitación de tu equipo" title.

## Conventions
- No issues. Comments and identifiers in English, texts via i18n.

## Decisions
- No conflicts with `context/decisions/`.

## Risks
- The public preview now receives the JWT; an invalid, expired or revoked token gives `viewer_relation: null`, never 401 (covered by specs).
- `backBehavior="history"` also changes back between the visible tabs (returns to the previous tab, not to Hoy). This is consistent with scope point 1.

## Blockers
- None.

## Suggestions
- `mobile/src/app/(app)/edit-profile.tsx:43-45`: the loading state has no `ScreenHeader`, so there is no back arrow while the profile loads; if `getProfile` fails the spinner stays (the latter predates this change).
- `novaspec/guardrails/review-checks.sh`: fix the `awk` syntax error in a separate change.

## Verdict
✓ Ready for /nova-wrap
