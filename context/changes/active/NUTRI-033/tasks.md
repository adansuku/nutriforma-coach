# Plan + tasks: NUTRI-033

## Strategy
Contract fixed in `proposal.md`; backend and app are built in parallel, then test audit, docs and review.

## Safety net
- No migration; additive endpoints. Rollback: revert the PR.
- What can break: Devise routes of `User` (login/register specs cover them), the login screen (existing Jest tests).

## Tasks
- [x] 1. Backend: endpoints, job, mailer, routes, `mailer_sender`, i18n, specs, API contract
- [x] 2. App: API client, `/forgot-password`, `/reset-password`, login link, titles, i18n, Jest
- [ ] 3. Test audit against the success criteria and full gates
- [ ] 4. Docs: user manual + screenshots, deployment and dev docs
