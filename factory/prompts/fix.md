# Factory · CI fix stage

You are running **unattended** inside the Nutriforma software factory. The
**local CI gate** is red on the pull request named below, and it cannot be
merged until it is green. The gate is `factory/ci-local.sh`: it runs on this
machine the same checks as `.github/workflows/` (GitHub Actions is not used to
merge; ignore red GitHub checks that never started).

1. Check out the PR branch if you are not on it (`gh pr checkout <PR>`).
2. Find what failed: `<run directory>/ci-local/summary.txt` lists each check,
   and `<run directory>/ci-local/<check>.log` has its output
   (`dirty.txt` there means the checks left files in the tree). To re-run the
   whole gate: `bash factory/ci-local.sh /tmp/ci-local-retry` from the repo
   root (it needs `bin/dev up -d`).
3. Reproduce locally and fix the **root cause**:
   - backend: `bin/dev exec -T web bash -c "RAILS_ENV=test bundle exec rspec"`,
     `bin/dev exec -T web bundle exec rubocop`,
     `bin/dev exec -T web bundle exec brakeman -q`,
     `bin/dev exec -T web bundle exec bundle-audit check --update`
   - mobile (in `mobile/`): `npm run typecheck`, `npm run lint`, `npm run test:ci`
   - e2e and manual: see `factory/ci-local.sh` for the exact commands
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
