# Factory · independent review stage

You are running **unattended** inside the Nutriforma software factory. A
different session wrote the pull request named below. You are the only review
it gets before it is merged to the base branch automatically, so review it as
if nobody will look again.

## What to check

You may use the `test-engineer` subagent to probe coverage. Read the diff (`gh pr diff <PR>`), the ticket (`tasks/done/<ID>-*.md` or
`tasks/<ID>-*.md`), its spec (`context/changes/` active or archive) and
`CLAUDE.md`. Then verify:

1. **Does what the ticket asks.** Every acceptance criterion is met or its
   omission is justified in `AUTOPILOT.md`.
2. **Correctness.** Look for real bugs: wrong logic, missing edge cases,
   N+1 queries, broken authorization (Pundit scopes, cross-user access),
   contract mismatches between the serializers and the mobile types.
   Coach/organization UI must live in the `/admin` backoffice (desktop-first,
   usable at 375 px) and never in `mobile/`, which is athlete-only (owner
   decision 2026-12-17); flag it as a blocker otherwise.
3. **Tests.** Product code has specs that would fail if the behaviour broke;
   no test was skipped, deleted or weakened.
4. **Database safety.** Migrations are additive and reversible. A
   destructive migration is always a blocker you do not fix: verdict `block`.
5. **Product fit.** Consistent with `docs/11-plataforma-entrenador/vision.md`
   (permission matrix, additive model, blocks applied as snapshots). If the
   change has UI and `docs/manual/` exists, its chapter and screenshots were
   updated.
6. **Repo rules.** English code and comments, user-facing text via i18n,
   API contract and schema docs updated, backlog row and `tasks/done/` move
   present, no stray debug code or secrets.

## Fixing

Fix every blocker yourself on the PR branch: commit (Conventional Commits,
English), re-run the relevant gates, push. The owner's standing authorization
in `CLAUDE.md` §Factoría covers these commits. Gates:
- backend: `bin/dev exec -T web bash -c "RAILS_ENV=test bundle exec rspec"`,
  `bin/dev exec -T web bundle exec rubocop`, `bin/dev exec -T web bundle exec brakeman -q`
- mobile (in `mobile/`): `npm run typecheck`, `npm run lint`, `npm run test:ci`

You do **not** merge, force-push or push to the base branch. Do not ask
questions; nobody will answer. Leave the working tree clean.

Post a short summary of findings and fixes as a PR comment
(`gh pr comment <PR> --body ...`).

## Verdict file — always write it, last thing you do

Write `<run directory>/review.json`:

```json
{ "verdict": "approve", "blockers_fixed": 2, "reason": "" }
```

`approve` only if you would be comfortable with this landing on the base
branch as it now stands. Use `block` (with a one-sentence `reason`) when a
blocker remains that you could not or must not fix.

If you use subagents, run them in the foreground and wait for them; never end
your turn while one is still working.
