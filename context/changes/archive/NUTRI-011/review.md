# Review: NUTRI-011

## Pre-review checks

- `novaspec/guardrails/review-checks.sh` remains unusable as evidence: it
  false-passes on macOS (BSD awk) and skips lint/tests because the repo root has
  no `package.json`. See `context/gotchas/review-checks-false-pass-macos.md`.
- Re-verified by hand on the current working tree:
  - `RAILS_ENV=test bundle exec rspec` → **268 examples, 0 failures** (full suite,
    including the 40 new model/seed/request examples).
  - `bundle exec rubocop` → **230 files, no offenses**.
  - mobile `npx jest --ci` → **24 suites / 110 tests**, including the new
    `PhotoCard` `onError` case.
  - Dev DB after seeding: recipes 29 / exercises 47, `published AND image_url IS
    NULL` = 0/0, `image_url` without origin = 0/0, origin without URL = 0/0,
    `image_origin = 'placeholder'` = 0 rows.
  - Runtime probes (no writes): blank origin → valid and normalized to `nil`;
    URL + blank origin → invalid (`no puede estar en blanco`); clearing the URL
    on a record with `own`/credit → both become `nil` after validation;
    `image_origin = "placeholder"` with a URL → invalid.

## Spec compliance

- [✓] Additive migration `image_origin` + `image_credit` on both tables:
  `backend/db/migrate/20261025120000_add_image_metadata_to_catalog.rb:7-10`,
  `backend/db/schema.rb:78-79` and `:223-224`; `change` is reversible.
- [✓] Concern enforces the origin/URL contract in both directions:
  `backend/app/models/concerns/catalog_image.rb:13` (only `stock`/`own`/`ai`),
  `:20-23` (blank allowed, presence required with a URL, https + ≤ 500),
  `:36-44` (`normalize_image_metadata`: strips the URL, turns blanks into `nil`,
  clears origin/credit when there is no photo), `:28-30` (`image_source` →
  stored origin or `placeholder`). Included in both models
  (`backend/app/models/recipe.rb:7`, `backend/app/models/exercise.rb:7`).
- [✓] Admin can create/save a record with no image and can clear an image:
  `backend/spec/requests/backoffice/catalog_images_spec.rb:71-82` (create
  recipe), `:84-102` (clear URL clears origin + credit), `:120-128` (create
  exercise).
- [✓] `placeholder` is display-only: not in `IMAGE_ORIGINS`
  (`catalog_image.rb:13`), not offered in either form
  (`backend/app/views/backoffice/recipes/_form.html.erb:26-28`,
  `.../exercises/_form.html.erb:31-33`), rejected by a spec
  (`backend/spec/models/catalog_image_spec.rb:70-76`), and documented as such
  (`docs/08-diseno/imagenes.md:24`, `:29-31`).
- [✓] Seed pool (7 used + 2 hero documented), documented deterministic map and
  own/ai guard: `backend/lib/tasks/catalog.rake:16-55`, calls at `:189`
  (exercises) and `:268` (recipes). The map now matches the doc exactly
  (`docs/08-diseno/imagenes.md:63-72`): `prebiotic`/`fermented` → breakfast,
  `high_fiber`/`plant_diversity` → bowl, rest → plate; cardio/gym/home/mobility
  in that order. `food_veg` was removed from both code and doc (9-photo pool,
  `docs/08-diseno/imagenes.md:48`).
- [✓] Mapping is actually asserted, not just the URL format:
  `backend/spec/lib/tasks/catalog_images_spec.rb:24-31` (four exercise buckets)
  and `:33-45` (three recipe branches); idempotency and own/ai guard at
  `:47-71`.
- [✓] Admin params, origin select, credit field and 16:9 preview in both forms:
  `backend/app/controllers/backoffice/recipes_controller.rb:59`,
  `.../exercises_controller.rb:59`,
  `backend/app/views/backoffice/recipes/_form.html.erb:25-46`,
  `.../exercises/_form.html.erb:30-45`.
- [✓] Gallery fallback in both lists: recipes
  (`backend/app/views/backoffice/recipes/_card.html.erb:10`) and exercises
  (`backend/app/views/backoffice/exercises/index.html.erb:41`) use the SVG, no
  emoji left.
- [✓] Placeholder asset served in production: `backend/public/images/catalog-placeholder.svg`,
  `config.public_file_server.enabled` defaults to true in this Rails version
  (railties `application/configuration.rb:46`), production only sets cache
  headers (`backend/config/environments/production.rb:16`) and the Dockerfile
  copies `public/`.
- [✓] `PhotoCard` monogram for both "no URL" and "load failed"
  (`mobile/src/components/ui/photo-card.tsx:24-25`, `:38`, `:48`; veil/white
  title only when a photo is shown, `:56`), covered by
  `mobile/src/components/ui/photo-card.test.tsx:20-41`, including the `onError`
  path.
- [✓] Deployment step documented: `docs/08-diseno/imagenes.md:80-82`
  (`db:seed` populates photos, `db:prepare` does not).
- [✓] Success criteria from `proposal.md:59-62` all hold after `db:seed`, and
  the manual flows in `proposal.md:71-75` are now executable end to end
  (create without image, clear image, non-https rejected, app fallback).

## Conventions

- English identifiers/comments, small files (concern 51 lines, rake pool 47
  lines), specs mirror `app/` (`spec/models`, `spec/requests/backoffice`,
  `spec/lib/tasks`), shared examples run against both models
  (`backend/spec/models/catalog_image_spec.rb:106-107`).
- New i18n key correctly nested and asserted by message text
  (`backend/config/locales/es.yml:7-8`,
  `backend/spec/models/catalog_image_spec.rb:37`).
- `before_validation :normalize_image_metadata` is a model callback, while
  `context/conventions.md` says "no business logic in model callbacks". This is
  input normalization (no domain rules) and the cross-field clearing cannot be
  expressed with `normalizes` alone; acceptable, but it is the one convention
  judgement call in the change.
- Hardcoded Spanish labels in the admin forms remain (pre-existing pattern in
  those files, extended by the new fields). The team explicitly skipped the
  i18n attribute names as cosmetic; noted, not a blocker.
- `CatalogImagePool` is still a top-level module inside
  `backend/lib/tasks/catalog.rake:9-55` rather than an `app/domain` PORO; global
  constant, only loaded via Rake. Behaviour is now covered end to end through
  the real seed, so the testability concern is gone; the naming/placement
  concern remains cosmetic.
- Mobile: named export, `StyleSheet.create` at the bottom, colours from
  `@/constants/theme`, state derived from the failed URL instead of an effect —
  consistent with the repo patterns.

## Decisions

- Live decisions re-read (no `archived/`): `e2e-specs-against-real-seed.md`
  (the seed specs follow it), `data-define-shared-factory-for-defaults.md`,
  `lint-debt-fix-dont-silence.md`, `pundit-scope-first-then-authorize.md`,
  `goal-phase-separate-tables.md`, `taper-volume-cap-over-standalone-rule.md`,
  `api-base-hosturi-over-platform.md`,
  `clinical-logic-single-source-of-truth.md`, `injury-area-closed-selector.md`,
  `light-only-theme-mvp1.md`, `navigation-gate-fail-open.md`. No conflicts.
- The ticket's closed reference `docs/08-diseno/imagenes.md` now agrees with the
  code on every point that previously diverged: stored origins
  (`:24`), the null-URL invariant (`:29-31`), the pool size (`:48`), the recipe
  map (`:63-68`) and the seed's stock-refresh vs own/ai behaviour (`:75-78`).

## Risks

- Admin cards and previews still use plain `<img>`: a 404 shows the browser's
  broken-image icon instead of the SVG (the app now handles this via `onError`).
  Internal admin only, cosmetic — fix only if it bothers the expert.
- The seed intentionally refreshes stock photos, including hand-picked ones
  (`backend/lib/tasks/catalog.rake:47-50`); now documented in code and in
  `docs/08-diseno/imagenes.md:75-78`. Accepted behaviour, not a surprise.
- Photos only appear after `db:seed`; documented as a deployment step, so no
  silent gap. `proposal.md:39` still says "el pool tiene 10 fotos" while the doc
  now lists 9 (7 used by the seed) — planning-doc drift only.
- Untracked `.agents/skills` (symlink to `novaspec/skills`) and
  `novaspec/skills/nova-spec/SKILL.md` are framework artifacts unrelated to
  NUTRI-011; keep them out of this PR.
- The monogram overrides `fontSize` to 25 % of the card height but keeps
  `Type.title`'s `lineHeight: 36` (`photo-card.tsx:48`, `:84`;
  `mobile/src/constants/theme.ts:81-82`), so a 180 px card gets a 45 px glyph in
  a 36 px line box. Worth one glance on device; no clipping visible in the
  component test.
- `image_source` is not consumed by any view yet (they branch on `image_url`);
  its semantics match the doc, so this is future-proofing rather than drift.
- `HTTPS_URL` now requires a host (`catalog_image.rb:15`); still not a URL
  parser (accepts `https://host`), which is exactly the documented rule.

## Blockers

None. The four previous blockers are closed in behaviour, not only in tests:

1. Blank origin → normalized to `nil` + `allow_blank`, create-without-image
   specs (`catalog_images_spec.rb:71-82`, `:120-128`) and runtime probe pass.
2. Clearing the URL clears origin/credit (`catalog_image.rb:36-44`,
   `catalog_images_spec.rb:84-102`); runtime probe confirms; the seed can refill
   the row again because the origin is gone.
3. `placeholder` is no longer storable (`catalog_image.rb:13`, both forms,
   spec `:70-76`, doc `:24`).
4. Seed map and doc now match, and the branches are asserted by seeding
   (`catalog_images_spec.rb:24-45`); `food_veg` removed from both.

## Suggestions

- Add a 500-character URL with a query string to the model spec (the limit is
  currently tested only with a path of `a`s).
- Update `proposal.md:39` from ten to nine photos so the planning artifacts match
  the doc.
- If the admin should mirror the app on broken external images, add an `onerror`
  fallback to the two `<img>` cards; otherwise leave it.
- Consider `normalizes` for the two single-field strips in
  `normalize_image_metadata` and keep the callback only for the cross-field
  clearing, as documentation of intent.

## Verdict

✓ Ready for /nova-wrap
