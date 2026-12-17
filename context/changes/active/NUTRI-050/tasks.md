# Plan + tasks: NUTRI-050

## Strategy
Fix the API contract of the two read-only endpoints first, then build backend and mobile in parallel (mobile against the contract with mocked API in tests), then audit coverage and run gates, then docs + manual screenshots.

## Files to touch
- `backend/config/routes.rb`, `backend/app/policies/coach_client_policy.rb`, `backend/app/policies/client_reach.rb` (no new i18n keys were needed: only existing 401/404 errors).
- `mobile/src/app/index.tsx`, `mobile/src/app/(app)/_layout.tsx`, `mobile/src/app/_layout.tsx`, `mobile/src/i18n/es.ts`.
- `docs/03-api/contrato-api.md` (new §14), `docs/11-plataforma-entrenador/vision.md`, `tools/screenshots/screens.json`, `docs/manual/entrenador/`, `context/services/{backend,mobile}.md` (wrap).

## New files
- `backend/app/controllers/v1/{organization_dashboards,client_overviews}_controller.rb`, `backend/app/queries/coach_dashboard_query.rb` (name indicative), serializer(s), request/policy/query specs.
- `mobile/src/app/(coach)/{_layout,index,clients/index,clients/[id],settings,calendar,library,blocks,messages,ai}.tsx`.
- `mobile/src/api/{organizations,clients,dashboard}.ts` + tests; `mobile/src/features/coach-panel/` (sidebar, current org hook, helpers) + tests.

## Safety net
- Reversibility: additive (new routes, new screens); no migrations.
- What can break: entry gate for athletes, `(app)` layout.
- Rollback plan: revert the PR.

## Characterization tests (or verification)
- [x] Existing gate/auth/mobile suites and backend suite green before and after (run in each task).

## Tasks (15–60 min)
- [x] 1. Backend: `GET /organizations/{org}/dashboard` (query object, policy scope `view_clients`, counts, pending_checkins, skipped_sessions, alerts) + request specs per role — backend-engineer.
- [x] 2. Backend: `GET /organizations/{org}/clients/{id}/overview` (`view_client_data` reach; profile, goals, injuries, check-ins, progress, plans summary; invited → empty) + request/policy specs — backend-engineer.
- [x] 3. Mobile: API modules (`organizations`, `memberships`, `invitations`, `clients`, `dashboard`, `overview`) typed to the contract + tests — ui-engineer.
- [x] 4. Mobile: role routing (index gate, `(app)` → coach redirect), `(coach)/_layout` with responsive sidebar/drawer, current-org hook, placeholders + tests — ui-engineer.
- [x] 5. Mobile: Inicio (dashboard), Clientes (list, filter, search, invite sheet), ficha de cliente, Ajustes (members, invitations) + screen tests — ui-engineer.
- [x] 6. Coverage audit vs acceptance and permission matrix; full gates backend + mobile — test-engineer.
- [x] 7. Docs: API contract §14, vision note, manual chapter for the coach + screens in `screens.json` + regenerate screenshots — docs-writer.
