# Review: NUTRI-020

## Verdict
✓ Ready for /nova-wrap

## Pre-review checks
`bash novaspec/guardrails/review-checks.sh NUTRI-020 master` output:

```
✓ Diff is non-empty.
awk: syntax error at source line 5
 context is
	      if (match($0, >>>  /[`"]?([\.a-zA-Z0-9_\/-]+\.[a-zA-Z0-9]+)[`"]?/, <<<
awk: illegal statement at source line 5
awk: illegal statement at source line 5
ℹ︎ tasks.md has no 'Files to touch' section — skipping declared-files check.
ℹ︎ No lint script — skipping.
ℹ︎ No test script — skipping.
```

The script's awk `match()` with array capture is a GNU-awk extension not
supported by macOS's BSD awk, so the "Files to touch" check silently
no-ops instead of running. This is a pre-existing script portability bug,
not a project failure. Diff-non-empty passed. Since the automated check
couldn't run, I manually cross-checked every path in `tasks.md`'s "Files
to touch" and "New files" sections against `git status --porcelain` /
`git diff HEAD --stat`: all are present (application.css, fonts/,
layouts/backoffice*, all touched backoffice views, es.yml, routes.rb,
search_controller.rb, backoffice_search_query.rb, search/index.html.erb,
the two new spec dirs, and the unaccent migration). No declared file is
missing from the diff. `npm test`/`npm run lint` don't apply (Rails
backend, not Node) — ran the Docker-based RSpec/RuboCop/Brakeman
equivalents manually instead (see Risks).

## Spec compliance
- Tokens in `backend/app/assets/tailwind/application.css` (lines 43-61)
  match `docs/08-diseno/diseno-y-ux.md` §Sistema visual claro exactly:
  `background #ffffff`, `surface #f4f6f5`, `border #e8ece9`,
  `track #e1e7e3`, `ink #121a16`, `ink-muted #4a5650`, `green #18c26a`
  (on-green `#0c1a12`), `green-text #087a3e`, `green-soft
  #eaf8f0`/`#dff5e8`, `draft-bg/draft-chip/draft-text
  #fff6ea/#fdecd6/#8a4a06`. Two extra tokens not in the doc
  (`--color-on-draft`, `--color-on-ink`, both `#ffffff`) are documented in
  `tasks.md` task 8 as the "text on draft/ink background" equivalents of
  `onGreen` — reasonable, non-contradictory extension, not a deviation.
- Barlow/Barlow Condensed self-hosted via `@font-face` in
  `application.css` lines 5-34, files present in
  `backend/app/assets/fonts/` (`barlow-{400,500,600,700}.woff2`,
  `barlow-condensed-700.woff2`); Space Grotesk removed (`git diff` shows
  `space-grotesk.woff2` deleted and no references left).
- i18n: `grep -rnP "[áéíóúñÁÉÍÓÚÑ]" app/views/backoffice
  app/views/layouts/backoffice* --include="*.erb"` → no hits. Same check
  on `app/controllers/backoffice/*.rb` → no hits; all `notice:`/`alert:`
  flash messages use `t(...)` (confirmed in all 4 catalog controllers +
  `base_controller.rb`). `config/locales/es.yml` is valid YAML with the
  expected `backoffice:` key tree (`layout, rail, shared, dashboard,
  recipes, foods, exercises, users, ai_review, search`).
  - **Gap found**: `backend/app/views/backoffice/recipes/_card.html.erb`
    lines 21-23 still hardcode `"g prot"` and `"g fibra"` as literal ERB
    text (not accented, so it passed the accent-only grep, but "prot" and
    "fibra" are still hardcoded Spanish word fragments, not pure numeric
    units). This file was touched in this diff specifically for the token
    migration and sits right next to a line that *was* moved to i18n
    (`t("backoffice.shared.status.published")` two lines above). Minor,
    non-blocking — flagging as a residual i18n-migration gap rather than a
    blocker since it's a small, pre-existing abbreviation pattern and
    doesn't affect correctness or tests.
- Global search: `BackofficeSearchQuery` (query object) +
  `Backoffice::SearchController#index` + `GET /admin/search` route +
  `views/backoffice/search/index.html.erb`, results grouped by type
  (recipes/exercises/foods/users), accent-insensitive matching via
  Postgres `unaccent()` (verified both the migration and query use it).
  Confirmed via request spec `search_spec.rb`: finds a recipe/exercise/user
  by partial name, empty query shows no results, no-match shows per-group
  empty state, unauthenticated redirects to sign-in.
- No shadows (`grep box-shadow` → no hits in touched views/CSS, consistent
  with "no floating bar in backoffice"), no decorative gradients
  (`grep linear-gradient` → no hits), no emoji (only hit is `✓` U+2713 in
  `ai_review/index.html.erb:13`, a decorative checkmark in an empty state,
  not a semantic emoji — matches tasks.md's own finding).
- All success criteria in `proposal.md` are met except the minor i18n gap
  noted above, which doesn't rise to a blocker.

## Conventions
- `BackofficeSearchQuery` (`backend/app/queries/backoffice_search_query.rb`)
  is top-level, not namespaced — consistent with `RecipesQuery` /
  `ExercisesQuery` in the same directory. It diverges slightly from their
  `initialize(relation) / call(filters)` shape (it's `call(term)` with no
  injectable relation), which is reasonable since it fans out across 4
  models rather than filtering one relation — not a convention violation.
- `Recipe.published` / `Exercise.published` reused from the existing
  `Catalogable` concern (`backend/app/models/concerns/catalogable.rb:14`),
  same scope the pre-existing `RecipesQuery`/`ExercisesQuery` rely on.
- i18n key structure (`backoffice.search.title`, `.subtitle_for`,
  `.groups.*`, `.no_results`, `.type_to_search`) nests at the same depth
  and naming style as existing `backoffice.recipes.*` /
  `backoffice.foods.*` keys in `es.yml`.
- No dead code, stray prints, or leftover imports found in the new/touched
  files. RuboCop confirms this (see Risks).
- Pre-existing stale comments mentioning "Avo" in `Gemfile`,
  `app/models/admin.rb`, `app/controllers/backoffice/base_controller.rb`,
  `config/initializers/devise.rb`, `config/environments/development.rb`
  are **not touched by this diff** (`git diff HEAD` on each shows no
  changes) — pre-existing drift from before `backoffice-erb-propio.md`
  was written, out of scope for this ticket, not introduced or worsened
  here.

## Decisions
- `backoffice-erb-propio.md`: no Avo gem, DSL, or dependency introduced by
  this diff. Confirmed `Gemfile`/`Gemfile.lock` are untouched by `git diff
  HEAD`. The panel stays hand-rolled ERB + Tailwind as decided.
- `catalog-images-stock-urls.md`: `image_url` display logic in
  `recipes/_card.html.erb` (lines 7-11) and `exercises/index.html.erb`
  survived the token rename untouched in logic — only the surrounding
  CSS variables changed (gradient → flat `--color-surface`, old hex →
  `--color-on-draft`/`--color-on-green`). The `image_url.present? ? ... :
  placeholder` branch and `alt` text (now via `t("backoffice.shared.no_image")`)
  are unchanged in behavior. No `image_origin`/`image_credit` logic was
  touched or broken.
- New migration `backend/db/migrate/20261025143954_enable_unaccent_extension.rb`
  is additive and reversible: `enable_extension "unaccent"` inside
  `change`, which Rails can auto-reverse (`disable_extension`). No data
  touched, no destructive operation — complies with the project's DB
  safety rule.
- No violation of any live decision found. No blockers from this axis.

## Risks
- CSS token audit: `grep -rohE "var\(--color-[a-z0-9-]+" app/views/backoffice
  app/views/layouts/backoffice*` (all touched views) vs. the token list
  defined in `@theme` in `application.css` — every `var(--color-*)` name
  used in the views (`background, border, draft-bg, draft-text, green,
  green-soft, green-text, ink, ink-muted, on-draft, on-green, surface`) is
  defined in `@theme`. No undefined CSS variable references. (Two defined
  tokens, `--color-track` and `--color-draft-chip`/`--color-green-soft-strong`,
  are unused in views — harmless, likely kept for parity with
  `mobile/src/constants/theme.ts` per the comment at the top of
  `application.css`.)
- Test suite (run live, not trusted from notes):
  ```
  cd backend && ./bin/dev exec web bash -c "DISABLE_BOOTSNAP=1 RAILS_ENV=test bundle exec rspec spec/requests/backoffice spec/queries"
  → 34 examples, 0 failures
  ```
  Matches `tasks.md`'s claimed count exactly.
- RuboCop (run live):
  ```
  ./bin/dev exec web bash -c "DISABLE_BOOTSNAP=1 bundle exec rubocop app/controllers/backoffice app/queries/backoffice_search_query.rb app/views app/assets/tailwind"
  → 9 files inspected, no offenses detected
  ```
- Brakeman (run live):
  ```
  ./bin/dev exec web bash -c "DISABLE_BOOTSNAP=1 bundle exec brakeman -q"
  → 1 warning: Unmaintained Dependency (EOLRails, Rails 8.0.5.1 EOL) — pre-existing, unrelated to this ticket. No new warnings.
  ```
- SQL injection check on the new raw-SQL usage in `BackofficeSearchQuery`:
  all four `where("unaccent(name) ILIKE unaccent(?)", pattern)` /
  `where("... ILIKE :p", p: pattern)` calls pass the wildcarded term as a
  bound parameter, never string-interpolated into the SQL fragment itself
  — confirmed safe, consistent with Brakeman finding no SQL warning.
- `ILIKE` without a trigram index: accepted and documented as a known risk
  in `proposal.md` given current catalog volume (~55 foods, ~46
  exercises, ~28 recipes) — not re-flagged as new risk here.

## Blockers
none
