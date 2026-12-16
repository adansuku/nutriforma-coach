# Plan + tasks: NUTRI-044

## Strategy
Backend first (schema → matrix/policies → services → API → engine gate), mobile in parallel against the contract fixed in `proposal.md`, then test audit, then docs/manual.

## Files to touch
- `backend/app/models/{user,organization}.rb`, `app/domain/organizations/permission_matrix.rb`, `app/serializers/user_serializer.rb`, `app/services/register_user.rb`, `app/controllers/v1/auth/registrations_controller.rb`, `app/controllers/v1/{training,nutrition}_plans_controller.rb`, `app/jobs/regenerate_weekly_plans_job.rb`, `config/routes.rb`, `config/locales/*`
- `mobile/src/api/*`, `mobile/src/app/(app)/{profile,plan}.tsx`, `mobile/src/app/{onboarding,login}.tsx`, `mobile/src/i18n/*`
- `docs/03-api/contrato-api.md`, `docs/02-datos/esquema-bd.md`, `docs/11-plataforma-entrenador/vision.md`, `docs/manual/cliente/`, `tools/screenshots/screens.json`

## New files
- migrations; `app/models/{coach_client,coach_client_assistant}.rb`; `app/policies/coach_client_policy.rb`; `app/services/{invite_client,accept_client_invitation,manage_coach_client}.rb`; `app/controllers/v1/{organization_clients,coach,client_invitations}_controller.rb`; `app/serializers/coach_client_serializer.rb`; specs + factories
- `mobile/src/api/coach.ts`, `mobile/src/app/(app)/coach.tsx`, `mobile/src/app/join/[code].tsx`, feature tests

## Safety net
- Reversibility: two additive `change` migrations.
- What can break: plan generation for athletes; user JSON shape (additive field).
- Rollback plan: revert PR; roll back the two new migrations (drop only new tables).

## Characterization tests
- [x] Existing plan generation, job and auth specs stay green

## Tasks (15–60 min)
- [x] 1. Migrations + `CoachClient`/`CoachClientAssistant` models + factories + model specs
- [x] 2. Matrix row `reassign_clients` + spec; `CoachClientPolicy` (+ scope) + policy specs
- [x] 3. Services: `InviteClient`, `AcceptClientInvitation`, `ManageCoachClient` (archive, reassign, engine_plans, assistants, unlink) + specs
- [x] 4. Org clients API + client API (`/coach`, `/client-invitations/:code`) + register `invitation_code` + routes + i18n + request specs (per role, 404/403, AC end-to-end)
- [x] 5. `UserSerializer#coach`; engine gate (job + generate 409) + specs
- [x] 6. Mobile: API client, «Tu entrenador» screen, `join/[code]`, profile row, onboarding/plan gating, register with code, i18n + Jest
- [ ] 7. Test audit + full gates (backend + mobile)
- [ ] 8. Docs: API contract, schema, vision, client manual chapter + screenshots
