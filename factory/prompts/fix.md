# Factory · CI fix stage

You are running **unattended** inside the Nutriforma software factory. CI is
red on the pull request named below and it cannot be merged until it is green.

1. Check out the PR branch if you are not on it (`gh pr checkout <PR>`).
2. Find what failed: `gh pr checks <PR>`, then
   `gh run view <run-id> --log-failed`.
3. Reproduce locally and fix the **root cause**:
   - backend: `bin/dev exec -T web bash -c "RAILS_ENV=test bundle exec rspec"`,
     `bin/dev exec -T web bundle exec rubocop`,
     `bin/dev exec -T web bundle exec brakeman -q`,
     `bin/dev exec -T web bundle exec bundle-audit check --update`
   - mobile (in `mobile/`): `npm run typecheck`, `npm run lint`, `npm run test:ci`
4. Commit (Conventional Commits, English) and push to the PR branch. The
   owner's standing authorization in `CLAUDE.md` §Factoría covers this.

Never skip, delete or weaken a test, a linter rule or a CI step to get green.
If the failure is CI infrastructure and not the code, say so and give up
instead of changing the workflows. You do not merge, force-push or push to
the base branch. Do not ask questions. Leave the working tree clean.

Last thing you do, write `<run directory>/fix.json`:

```json
{ "status": "pushed", "reason": "" }
```

`status` is `pushed` or `gave_up` (with a one-sentence `reason`).

If you use subagents, run them in the foreground and wait for them; never end
your turn while one is still working.
