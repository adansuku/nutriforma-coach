# NUTRI-100: Coach sign-up and member-invitation acceptance on the web

## Story
As a coach (or invited team member), I want to create my account or accept an
invitation in `/admin`, so that I can start using the panel without technical help.

## Scope
### In scope
- `GET/POST /admin/sign_up`: name, email, password, organization name →
  `RegisterUser` (role `coach`) → coach web session → `/admin/panel`. Linked from `/admin/sign_in`.
- `/admin/invitations/:token`: public page to accept a member invitation.
- Settings: invitation **link** with «Copiar» (new box + every pending row); no «token» wording.
- User manual (`docs/manual/entrenador/`) + screenshots; product/API docs.
### Out of scope
- Invitation email (NUTRI-059), email verification / billing (NUTRI-062),
  coach password recovery (NUTRI-103), athlete app changes, API changes, DB changes.

## Closed decisions
- Coach session = Warden scope `:coach` (`coach-web-session-warden-scope`); the sign-in
  step is shared with `Admins::SessionsController` (concern), never a JWT.
- Signing in here signs out a staff `Admin` session (and ends support mode).
- Sign-up: name and organization name are required on the web form (provisional).
- Signed-in coach or staff opening `/admin/sign_up` is redirected to their home.
- Invitation email is fixed by the invitation (not editable, not read from params).
- After accepting, the invited organization is the active one.
- Links are built from the request host; rows always show them (owner only).
- No rate limiting added (none exists on `/admin/sign_in` or the API) — provisional.

## Expected behavior
| Visitor on the invitation page | Result |
|---|---|
| no account for the invited email | form name + password → account, membership, panel |
| account exists for that email | password form → sign in + accept → panel |
| signed in (coach) with that email | «Aceptar invitación» button → panel |
| signed in (coach) with another email | clear «another email» message + sign-out button back to the link |
| already a member of the organization | says so, link to the panel |
| active client of the organization | clear message, nothing created |
| expired / revoked / accepted | clear message per state, no form (410) |
| unknown link | clear «link not valid» message (404) |
- Page shows organization name, role and who invited (omitted when staff invited: no inviter).
- Validation errors (short password, email taken, wrong password) re-render with 422; nothing is created.

## Success criteria
- A person with no account registers on the web and lands on `/admin/panel` with their organization.
- An owner creates an invitation, copies the link (also after reload) and the invitee,
  with or without an account, accepts it and gets the panel with that role.
- Expired, revoked or other-email invitations show a clear message.
- No UI text says «token». Texts via i18n (`es`, `en`). Tests green.

## Architectural impact
- Affected services: backend
- Added in build: athlete accounts see a warning before accepting (they lose their plan in the app).
- Referenced decisions: coach-web-session-warden-scope, permission-matrix-single-poro
- Requires a new decision?: no

## Risks
- Session fixation on the public forms: session renewed on sign-in; CSRF on.
- Password guessing on the invitation sign-in: unlimited, as `/admin/sign_in` and the API login
  (an open sign-up lets anyone make a link for any email).
- The invitation secret is in the URL path, so it reaches request logs (as `/v1/invitations/:token`).
