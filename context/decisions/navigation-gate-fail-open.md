# Navigation gate: fail-open on profile check

**Date**: 2026-07-21

## Decision
When the app can't determine whether the signed-in user has a profile
(network error → `hasProfile === null`), the entry gate routes to the app,
not to onboarding. Only a confirmed "no profile" (`false`) forces onboarding.

## Discarded alternative
Fail-closed: treat "unknown" as "no profile" and send to onboarding. Discarded
because a transient network blip would trap an existing user (who already has a
profile) in the onboarding wizard, unable to reach their plan.

## Why
An existing user losing access to their app over a flaky check is worse than a
brand-new user briefly seeing the app before the profile check resolves — the
new user has no data to break, and the `(app)` layout re-checks on load.

## Accepted cost
A profile-less user could momentarily glimpse the app shell if the check is
slow/failing, before being redirected. Acceptable: the tabs re-run the gate and
plan generation still requires a profile server-side.
