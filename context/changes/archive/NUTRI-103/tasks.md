# Plan + tasks: NUTRI-103

## Strategy
Two independent tracks over the routes fixed in `proposal.md`: public auth pages (recovery, consent) and the panel (account, rename). Then test audit, manual and review.

## Files to touch
- `backend/config/routes.rb`: the new routes
- `backend/app/mailers/password_reset_mailer.rb`: link to the panel page
- `backend/app/forms/account_form.rb`: consent
- `backend/app/services/accept_invitation.rb`: consent of an existing account
- `backend/app/controllers/admins/member_invitations_controller.rb`: consent
- `backend/app/controllers/backoffice/panel/settings_controller.rb`: rename
- `backend/app/views/layouts/backoffice/_account.html.erb`: link to «Mi cuenta»

## Safety net
- No migration, no `/v1` change. Rollback: revert the PR.
- What can break: staff recovery (`password_spec.rb`), sign-up and invitation specs, support mode specs.

## Tasks
- [x] 1. Privacy policy URL: helper, `PRIVACY_POLICY_URL` in `deploy.yml`, deployment doc
- [x] 2. Neutral recovery for staff and members, reset page, email, i18n, specs
- [x] 3. Consent in the web sign-up and the member invitation, specs
- [x] 4. «Mi cuenta»: name, email, password, consent date, export, menu link, specs
- [x] 5. Rename the organization in Ajustes, specs
- [x] 6. Test audit against the success criteria and full gates
- [x] 7. Coach and staff manual with screenshots
