# Review: NUTRI-100

Base: `master`, uncommitted changes (tracked and untracked). Focus: correctness and security of the new public pages in `backend/`.

## Pre-review checks
- `review-checks.sh` exits 0: diff non-empty; no lint or test scripts at the root.
- Its "Files to touch" step fails with an `awk` syntax error on macOS and is reported as skipped (guardrail issue, not from this change; `tasks.md` has no such section).
- Full gates (3053 specs, RuboCop, Brakeman) were reported as passed by the caller and not rerun.

## Spec compliance
- [✓] Sign-up: `RegisterUser` with the role set by the server, coach cookie session, no JWT, linked from `/admin/sign_in`, signed-in coach or staff redirected.
- [✓] Invitation page: every state of the table is handled with the specified status (200/404/410/422); the email always comes from the invitation; the joined organization becomes active.
- [✓] Staff session is signed out and support mode closed on sign-up, sign-in and register.
- [✓] Link with «Copiar» in the created box and pending rows; no "token" wording in the UI changes; texts via i18n.

## Conventions
- No issues. Controllers are thin, services are reused, and the shared sign-in concern replaces the private method in `Admins::SessionsController`.

## Decisions
- No conflicts (`coach-web-session-warden-scope`, `permission-matrix-single-poro`).

## Risks
- CSRF is on and tested; the session is renewed on sign-in; no mass assignment of role, email or token; user-supplied names are escaped.
- The invitation secret is a path segment, so parameter filtering does not hide it. `Started GET "/admin/invitations/<token>"` and the redirect line are written to production logs at `info`, and Sentry events can carry the URL. Whoever reads them can accept a pending invitation for an email that has no account yet.
- `proposal.md` says password guessing on the invitation sign-in "needs a valid secret link first". With public sign-up anyone can create an organization, invite any email and get such a link, which also shows whether the account exists. This adds little over `/admin/sign_in` and the API login, which have no rate limit either, but the mitigation as written does not hold.
- Without email verification (NUTRI-062), the owner holding a link can create the account for an email that has none. API registration already allows registering any email.

## Blockers
- None.

## Suggestions
- Filter the invitation token from request and redirect logs (and Sentry URLs), or record it as accepted risk next to NUTRI-059.
- Add rate limiting (Rails `rate_limit`) to `/admin/sign_in`, `/admin/sign_up` and the invitation POSTs, or open a ticket; correct the wording of the risk in `proposal.md`.
- `app/forms/account_form.rb`: two concurrent sign-ups with the same email would raise `ActiveRecord::RecordNotUnique` (500) from the unique index instead of a 422.
- `app/controllers/admins/member_invitations_controller.rb` `register`: if the invitation is revoked or accepted between `load_visit` and `RegisterUser`, `@state` and `@invitation` are stale, so the form is shown again with a 422 instead of the 410 page. Nothing is created. Reloading the invitation before `render_retry` would fix it.

## Verdict
✓ Ready for /nova-wrap
