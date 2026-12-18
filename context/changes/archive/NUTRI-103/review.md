# Review: NUTRI-103

Reviewed: `git diff master...HEAD` at `5ddcaaa` (100 files). Concurrent changes to `context/services`, `context/decisions`, `tasks/` and `AUTOPILOT.md` (later commit `efc3bef`) were left out.

## Pre-review checks
- `review-checks.sh NUTRI-103 master`: exit 0, but the declared-files check was skipped (BSD `awk`, gotcha `review-checks-false-pass-macos.md`) and lint/tests don't run at the root. Done by hand: the 7 files of `tasks.md` are in the diff; RuboCop on the touched `app/` folders clean; Brakeman 0 warnings; the 6 request specs of the ticket pass (168 examples). The full suite was not run again.

## Spec compliance
- [✓] A coach asks for the link, gets it and signs in with the new password; the old one fails: `BackofficePasswordResetEmailJob`, `MemberPasswordForm` over `ResetPassword` (rotates `jti`).
- [✓] Same response for existing and unknown emails: the controller only validates the format; the lookup is in the job.
- [✓] Name and password in «Mi cuenta»; a wrong current password shows on its field.
- [✓] Owner renames the organization and the menu shows it; coach and assistant: no form, 403 (`OrganizationPolicy#update?`).
- [✓] Neither sign-up creates anything without the consent; with it, `consented_at` is set in the same transaction.
- [✓] Consent date, export, how to close the account; es/en texts; manual and screenshots.
- No unjustified deviations.

## Conventions
- No issues: thin controllers, service objects, i18n, English comments, no leftovers.

## Decisions
- No conflicts. `coach-web-session-warden-scope`: `:coach` stays outside Devise's mappings and no JWT is issued. `password-reset-link-to-app-web`: extended as the proposal says; token created in the job, sent inline. `staff-support-mode-actor`: the rename uses `panel_actor` and is audited; the personal screens redirect. `permission-matrix-single-poro` and `pundit-scope-first-then-authorize`: respected.

## Risks
Security reading, no blocking finding:
- Enumeration: same status, location, body and flash for every email. «Mi cuenta» tells a signed-in member that an email is taken, as the public sign-up already does.
- Tokens: filtered from the logs, `Referrer-Policy: strict-origin`, single use, staff and member tokens not interchangeable. The query string in kamal-proxy's log is the trade-off already accepted in the decision.
- Sessions: renewed on the password change, closed on the reset, on every browser (salt) and JWT (`jti`).
- Mass assignment: only listed fields; role, token and email of the invitation come from the server.
- Consent: never stored with a wrong password, on a refused form or over an existing date.
- Redirects go to fixed internal paths; new ERB escapes everything (the only `_html` key interpolates a `link_to`).
- Safety net of `tasks.md`: present (no migration, no `/v1` change in behaviour, specs extended).

## Blockers
- None.

## Suggestions
1. `backend/app/controllers/admins/passwords_controller.rb:21-25`: the staff reset signs the admin in without clearing the support-mode key, although the comment says «as in Admins::SessionsController», which does `session.delete(KEY)`. Reproduced with a throwaway spec: support mode open, the admin's password changes elsewhere (their session falls, the key stays), a staff reset link is used in that browser → `/admin/panel` opens the old organization in support mode with no new `enter` event. By reading, not run: another admin using their link there would enter an organization they never opened, and master (Devise's own controller) behaves the same. Fix: delete the key in the same block.
2. `backend/app/controllers/backoffice/panel/settings_controller.rb:18-20`: the rename applies to the organization active in the session, not to the one on screen. Reproduced: owner of A and B opens Ajustes of A, switches to B in another tab, saves the first form → B gets the name meant for A. Fix: send the organization's id in the form and refuse a mismatch.
3. `backend/app/services/current_password.rb:6`, used by `account_passwords_controller.rb:15` and `accounts_controller.rb:18`: no limit on wrong current passwords (40 in a row on the password form, all 422; the email form has none either, by reading). Someone with a borrowed session can guess the password that is meant to stop them. The sign-in has no limit either, so it is not a new hole; a `rate_limit` on both updates, or a ticket that covers the sign-in too, would close it.

### Follow-up by the orchestrator
- 1 fixed: the staff reset deletes the support-mode key, with a spec.
- 2 not changed: every form in Ajustes works on the session's organization; noted in `AUTOPILOT.md`.
- 3 fixed for «Mi cuenta»: 20 submits per hour, account and form, with specs. The sign-in is noted in `AUTOPILOT.md`.

## Verdict
✓ Ready for /nova-wrap
