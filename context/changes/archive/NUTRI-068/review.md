# Review: NUTRI-068

## Pre-review checks
- `bash novaspec/guardrails/review-checks.sh NUTRI-068 master` → EXIT 0, but it is the known macOS false pass (`context/gotchas/review-checks-false-pass-macos.md`): BSD `awk` fails with `illegal statement`, the declared-files check is skipped, and lint/test are skipped because there is no root `package.json`. Treated as non-blocking. Checked by hand instead:
  - Declared files vs diff: every file in `## Files to touch` is in `git diff master`: `.ruby-version`, `Dockerfile`, `Dockerfile.dev`, `Gemfile`, `Gemfile.lock`, `config/application.rb`, `config/environments/development.rb`, `config/deploy.yml`, 5 controllers, 2 request specs and `context/stack.md`. The `backend/bin` mentioned in task 3 is unchanged. Discarding the `app:update` binstubs was a sound call, because `bin/dev` is the repo's own Docker wrapper.
  - Gates re-run in Docker (Ruby 3.3.14 aarch64, Rails 8.1.4.1). RSpec: 307 examples, 0 failures, no deprecation warnings in the output. RuboCop: 241 files, no offenses. Brakeman: 0 warnings, 0 errors, EOLRails and EOLRuby both checked. `bundle-audit check --update`: no vulnerabilities (advisory DB 2026-12-13).
  - Dev stack: `GET :5002/up` → 200. `GET :5002/admin` → 302 to `/admin/sign_in`, which returns 200.

## Spec compliance
- [✓] Ruby 3.3.0 → 3.3.14 is consistent across `backend/.ruby-version:1`, `backend/Dockerfile:11`, `backend/Dockerfile.dev:6` and the comment in `backend/config/deploy.yml:79`. `Gemfile.lock` has no `RUBY VERSION` section, and master didn't have one either, so there was nothing to bump. `setup-ruby` reads `.ruby-version` from `working-directory: backend`. I checked upstream that `ruby/setup-ruby` lists 3.3.14 and that `ruby/ruby-builder` ships `ruby-3.3.14-ubuntu-26.04-x64.tar.gz`. 3.3.0 has no 26.04 build, which is the root cause of the CI failure.
- [✓] Rails `~> 8.0.5` → `~> 8.1.4`, locked at 8.1.4.1. Brakeman no longer reports EOLRails.
- [✓] Every gem bundle-audit flagged is bumped with targeted updates, not a blanket one: crass 1.0.10, loofah 2.25.3, rails-html-sanitizer 1.7.2, nokogiri 1.19.7, msgpack 1.8.7, net-ssh 7.3.10, puma 8.2.0, rack 3.2.9, websocket-driver 0.9.2, websocket-extensions 0.3.0, and all Rails frameworks. Unrelated gems keep their versions, for example `connection_pool 2.5.5`, whose pin stays as decided.
- [✓] `json` pin re-evaluated and removed. Its comment tied the pin to Rails 8.0.5.1. Rails 8.1 `activesupport` now depends on `json` directly, and json 3.3.1 resolves. The JSON-heavy request suite passes. `app/`, `lib/`, `config/` and `spec/` have no direct use of `JSON.generate`, `JSON::State` or `quirks_mode`.
- [✓] `config.load_defaults 8.1` (`backend/config/application.rb:24`). The proposal allowed this if the suite passes, and it does. The choice is recorded in `context/stack.md`. I reviewed each 8.1 default against this codebase:
  - `action_on_path_relative_redirect = :raise`: every `redirect_to` uses `*_path`/`*_url` helpers, so there are no path-relative redirects.
  - `raise_on_missing_required_finder_order_columns`: every table has a uuid PK and there are no `id: false` tables or custom `implicit_order_column`.
  - `escape_json_responses = false` and `escape_js_separators_in_json = false`: the JSON API is consumed by the mobile app, not embedded in HTML.
  - `render_tracker = :ruby` and `remove_hidden_field_autocomplete`: harmless for the backoffice ERB.
  - `yjit` on outside local envs: only affects production, which isn't deployed yet.
- [✓] Rack deprecation handled: `:unprocessable_entity` → `:unprocessable_content` in `application_controller.rb:18`, `backoffice/{exercises,foods,recipes}_controller.rb:24,32`, `v1/auth/registrations_controller.rb:19`, and the two request specs. No `:unprocessable_entity` symbols remain in `app/`, `config/` or `spec/`. The specs that use numeric `422` are unaffected.
- [✓] Workflow untouched. `runs-on` and every step are the same, and nothing is silenced. `config/brakeman.ignore` doesn't exist.
- [✓] CI on `ubuntu-latest`:
  - `PLATFORMS` includes `x86_64-linux` and `x86_64-linux-gnu`.
  - Each platform-specific gem has an x86_64-linux variant or a generic ruby fallback: nokogiri `x86_64-linux-gnu`, pg `x86_64-linux`, tailwindcss-ruby `x86_64-linux-gnu`, thruster `x86_64-linux`, and bcrypt_pbkdf generic.
  - The remaining native gems (json, msgpack, puma, bootsnap, bcrypt, nio4r, date) compile from source on the runner.
  - `BUNDLED WITH 2.7.2` is unchanged and works with Ruby 3.3.14.
  - The frozen/deployment bundle from `bundler-cache` should resolve.
- [✓] Dev stack boots on Ruby 3.3.14 / Rails 8.1.4.1 on :5002.

## Conventions
- No issues. The one new config line (`development.rb:57-58`, `verbose_redirect_logs`) is the standard `app:update` output with an English comment. No user-facing strings were added, so the i18n rule doesn't apply. There is no dead code and nothing left over from debugging.

## Decisions
- No conflicts. The change matches `lint-debt-fix-dont-silence.md`: the deprecations are fixed in code, and no gate is silenced or ignored.

## Risks
- **Rails 8.1 schema dumper.** I believe 8.1 dumps `db/schema.rb` columns in alphabetical order. If so, the next migration run in dev will rewrite `schema.rb` with a large reorder-only diff. This is not a bug, but the next ticket with a migration should expect it, and reviewers should not mistake it for data changes.
- **Ruby 3.3 EOL is 2027-03-31.** Brakeman's EOLRuby check will start warning as that date gets close and will turn CI red again. A Ruby 3.4 bump is out of scope here, but it is worth a follow-up ticket.
- Runtime changes from puma 8.2 and rack 3.2.9 are covered by the full suite and the boot check. Production boot is a separate, already-broken item (solid_queue in `production.rb`, no `assets:precompile`) and is now logged in NUTRI-064.

## Blockers
- None.

## Suggestions
- Out-of-scope edits to the backlog are fine under the CLAUDE.md backlog rule:
  - the two NUTRI-064 bullets
  - the new NUTRI-069 ticket and its row in `tasks/README.md`

  These record work found during this ticket. Mention them in the PR description so they aren't a surprise.
- Consider a follow-up ticket for Ruby 3.4 before 2027-03, to avoid another EOL-driven CI break.
- `/nova-wrap` will still need to mark NUTRI-068 as done in `tasks/README.md:93` and move the ticket file to `tasks/done/`.

## Verdict
✓ Ready for /nova-wrap
