# NUTRI-071: No internal English values in the admin

Classification: **quick-fix** (views + locale + specs, no data, API or schema changes).

## Story
As staff, coach or organization member, I want `/admin` to show every closed value (profile, subscription, tags, origin) in Spanish, so that the panel never leaks internal English keys.

## Goal
Every value the backoffice renders from a closed vocabulary goes through i18n (`es` by default, `en` kept in sync). Stored values and the API stay in English.

## Scope
### In scope
- One view helper (`Backoffice::ValuesHelper#value_label(kind, value)`) → `t("backoffice.values.<kind>.<value>")`. Unknown values of free-text columns are shown as typed (they are coach/staff input, not internal keys).
- Locale vocabularies under `backoffice.values.*` (es + en): `goal`, `level`, `equipment`, `muscle_group`, `recipe_tag`, `food_source`.
- `users/show` profile card: goal, level, equipment translated (sport already via `sports.names`).
- `shared/_subscription_badge`: `backoffice.shared.subscription.*` fixed to «Gratis» / «Pro» / «Elite» (matches the selector).
- `recipes/_card` tags, `exercises/index` chips (muscle group, level, equipment), `foods/index` source badge.
- Edit forms that displayed raw keys inside inputs: exercise `muscle_group` (text field → select over the known groups, keeping an unknown saved value selectable) and recipe `tags` (comma text field → checkboxes over the known tags, unknown saved tags kept checked with their raw label). Submitted values stay the same English keys.
- Audit of the remaining backoffice views (dashboard, search, organizations, ai_review, users index) for any other raw value.
- Request specs per page asserting Spanish labels and the absence of the raw keys.
- Manual: regenerate `staff-*` screenshots with `tools/screenshots/run.sh`; touch the chapter text only if it quotes a raw value.

### Out of scope
- Stored values, API payloads, mobile app, admin sign-in (NUTRI-069), validation of free-text columns.

## Closed decisions
- Vocabulary lives in `backoffice.values.*` rather than reusing the form keys (`backoffice.exercises.form.level_*`…): one place per vocabulary, shared by badges, chips and forms. Existing form keys stay to avoid churn.
- Known vocabularies as constants: `Recipe::TAGS` (from the seeds/mobile `tag.*`: vegetarian vegan gluten_free lactose_free fermented prebiotic high_fiber plant_diversity polyphenols) and `Exercise::MUSCLE_GROUPS` (legs chest back shoulders arms core full_body). Not validated (provisional, free-text columns stay free).
- «Trail» (sports.names.trail) is the Spanish name of the discipline; kept as is.

## Success criteria
- `/admin/users/:id` with a profile `performance/trail/intermediate/gym` shows «Rendimiento», «Trail», «Intermedio», «Gimnasio» and none of the raw keys.
- Subscription badge shows «Gratis» for `free`.
- `/admin/recipes`, `/admin/exercises`, `/admin/foods` and their edit forms show Spanish tags/groups/levels/equipment/source.
- RSpec, RuboCop, Brakeman green; `staff-*` screenshots regenerated.

## Architectural impact
- Affected services: backend (backoffice)
- Requires a new decision?: no
