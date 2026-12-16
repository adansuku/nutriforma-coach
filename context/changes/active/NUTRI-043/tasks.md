# Plan + tasks: NUTRI-043

## Strategy
Additive schema first, then the matrix PORO and policies, then the API (registration, organizations, memberships, invitations) with request specs per role, then backoffice, then docs/manual.

## Files to touch
- `backend/app/models/user.rb`, `app/serializers/user_serializer.rb`, `app/controllers/v1/auth/registrations_controller.rb`
- `backend/config/routes.rb`, `config/locales/{es,en}.yml`
- `backend/app/views/backoffice/users/show.html.erb`, backoffice nav
- `docs/03-api/contrato-api.md`, `docs/02-datos/esquema-bd.md`, `docs/manual/staff/`, `tools/screenshots/screens.json`
- `mobile/src/**` `User` type (`role`, optional `memberships`)

## New files
- migrations; `app/models/{organization,membership,invitation}.rb`
- `app/domain/organizations/permission_matrix.rb`
- `app/policies/{organization,membership,invitation}_policy.rb`
- `app/services/{register_coach,accept_invitation,invite_member}.rb` (names indicative)
- `app/controllers/v1/{organizations,memberships,invitations}_controller.rb` (+ public invitation controller)
- serializers; backoffice `organizations` controller + views; specs + factories

## Safety net
- Reversibility: all migrations additive and reversible.
- What can break: athlete registration/login JSON; mitigated by existing auth specs.
- Rollback plan: revert PR; `db:rollback` the new migrations (drops only new tables/column).

## Characterization tests
- [x] Existing `spec/requests/v1/auth_spec.rb` stays green (athlete register/login)

## Tasks (15–60 min)
- [ ] 1. Migrations + models + factories + model specs — `db/migrate`, `app/models`
- [ ] 2. `Organizations::PermissionMatrix` + unit spec of every cell — `app/domain/organizations`
- [ ] 3. Policies + policy specs — `app/policies`
- [ ] 4. Coach registration + invitation-token registration + user JSON `role`/`memberships` — auth controller, services
- [ ] 5. Organizations / memberships / invitations API + routes + i18n — `app/controllers/v1`
- [ ] 6. Request specs: permission matrix per role × action, cross-org 404, AC end-to-end flow
- [ ] 7. Backoffice organizations index/show + request spec
- [ ] 8. Mobile `User` type gets `role` (and `memberships`)
- [ ] 9. Docs: API contract, DB schema, staff manual + screenshots
- [ ] 10. Gates: rspec, rubocop, brakeman (+ mobile typecheck/lint/test/export)
