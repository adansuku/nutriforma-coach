# Plan + tasks: NUTRI-071

## Strategy
Helper + locale vocabularies first, then each view/form, then request specs, then gates and the manual screenshots.

## Files to touch
- `backend/app/helpers/backoffice/values_helper.rb` (new) + spec
- `backend/config/locales/es.yml`, `en.yml` (`backoffice.values.*`, `backoffice.shared.subscription.*`)
- `backend/app/models/recipe.rb` (`TAGS`), `backend/app/models/exercise.rb` (`MUSCLE_GROUPS`)
- `backend/app/views/backoffice/users/show.html.erb`, `shared/_subscription_badge.html.erb`, `recipes/_card.html.erb`, `recipes/_form.html.erb`, `exercises/index.html.erb`, `exercises/_form.html.erb`, `foods/index.html.erb` (+ any other view the audit finds)
- `backend/spec/requests/backoffice/*_spec.rb`
- `docs/manual/img/*staff-*`, `docs/manual/staff/*.md` (only if text quotes raw values)

## Safety net
- Reversibility: revert the PR (no migrations).
- What can break: recipe/exercise create/update params (tags array, muscle_group) — covered by request specs.

## Tasks
- [x] 1. Helper, vocabularies, views and forms — backend/ (backend-engineer)
- [x] 2. Request specs per page (Spanish present, raw keys absent) + form submit specs — backend/spec (backend-engineer)
- [x] 3. Gates: RSpec, RuboCop, Brakeman
- [x] 4. Manual: regenerate `staff-*` screenshots (docs-writer)
