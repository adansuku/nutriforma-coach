# NUTRI-045: Biblioteca privada del entrenador (ejercicios, recetas, alimentos)

## Story
As a coach (owner/coach/assistant of an organization), I want my own private exercises, recipes and foods next to the global catalog, with search, filters, favorites and "duplicate from global", so that I can plan with content of my own that no other organization sees.

## Goal
Private library per organization on the same catalog tables (`organization_id` NULL = global), with an org-scoped CRUD API that applies the `edit_library` / `publish_library` cells of `Organizations::PermissionMatrix`, while every athlete-facing path (generators, `/v1/exercises`, `/v1/recipes`, substitutions, backoffice) keeps reading only the global catalog.

## Scope
### In scope
- Migration (additive): `exercises`, `recipes`, `foods` gain `organization_id` (uuid, null, FK, index), `created_by_id` (uuid → users, null, FK `on_delete: :nullify`), `copied_from_id` (uuid, null, no FK: the source may be deleted). New table `library_favorites(user_id, item_type, item_id, timestamps)` unique `(user_id, item_type, item_id)`, `item_type ∈ Exercise|Recipe|Food`.
- `Catalogable`: `belongs_to :organization/:created_by` (optional), scopes `global` (`organization_id IS NULL`) and `library_for(org)` = global **published** ∪ everything of `org`. `Organization has_many :exercises/:recipes/:foods`.
- Global-only reads (regression-protected): `GenerateTrainingPlan`, `GenerateNutritionPlan`, `ExercisesQuery`/`RecipesQuery` defaults, `V1::ExercisesController#show`, `V1::RecipesController#show`, `ApplySubstitution` (replacement must be `global.published`, else 404 — closes a pre-existing hole: today any id is accepted), backoffice catalog lists/search/dashboard counts, `lib/tasks/catalog.rake` lookups (`find_or_initialize_by` scoped to `global`).
- `RecipeFood` validation: the food is global or of the recipe's organization (global recipe → only global foods).
- Pure PORO `Nutrition::RecipeMacros` (`app/domain/nutrition/`): per-serving `kcal`, `protein`, `carbs`, `fat`, `fiber_g` = Σ(food `*_100g` × `quantity_g`/100) / `base_servings`; nil food values count as 0; ingredient without quantity counts as 0. Used by the library service for private recipes; also recomputes private recipes when one of their foods' macros change.
- API (`/v1/organizations/:organization_id/library/{exercises,recipes,foods}`), same shape for the three:
  - `GET` index (library_for org) with filters: common `q` (unaccent ILIKE on name), `status`, `origin` (`global`|`organization`), `favorites=true`; exercises `sport`, `muscle_group`, `equipment`, `level`, `type`; recipes `tags` (contains all), `exclude_allergens` (comma list), `kcal_min/max`, `protein_min/max`, `carbs_min/max`, `fat_min/max`; foods `tags`, `exclude_allergens`. Ordered by name.
  - `GET :id`, `POST`, `PATCH :id`, `DELETE :id`, `POST :id/duplicate`, `PUT|DELETE :id/favorite`.
  - Recipe body: `name, base_servings, instructions, tags[], image_url, image_credit, status, foods: [{food_id, quantity_g, note}]` (replaces ingredients; macros always computed, client values ignored). Exercise body: `name, type, muscle_group, equipment, sport, level, metrics[], video_url, image_url, image_credit, status`. Food body: `name, kcal_100g, protein_100g, carbs_100g, fat_100g, fiber_100g, allergens[], tags[], household_unit, status` (`source: own` forced). Image: `image_origin: own` forced when `image_url` given.
  - Response adds to the existing catalog fields: `status`, `origin` (`global`|`organization`), `organization_id`, `created_by_id`, `copied_from_id`, `favorite` (bool), `updated_at`; recipes also `allergens` and (detail) `foods`; image credit/origin.
- Policy `LibraryItemPolicy < OrganizationScopedPolicy` (context = org + item); service `Library::SaveItem` (create/update + ingredients + macros), `Library::DuplicateItem`.
- i18n es + en for every new error; API contract, DB schema doc, vision note, `context/services/backend.md`.

### Out of scope
- Any UI (NUTRI-050+). Pagination. Coached athletes seeing their coach's private items (comes with applying blocks/plans). Staff browsing org content in the backoffice. Recomputing global recipes' manual macros.

## Closed decisions
- Permissions (matrix unchanged, cells `edit_library`, `publish_library`): read/index/favorite = any member; create/edit = `edit_library` (assistant `:draft` → only creates drafts and only edits items currently in `draft` that stay `draft`); changing `status` (publish/unpublish) and `DELETE` = `publish_library` (owner all; coach `:own` = `created_by_id == user`; assistant never). Items with `created_by_id` NULL → owner only. *(default)*
- Non-member org or item of another org → **404**; global item on PATCH/DELETE → **403** (visible, read-only); member without permission → **403**; item in use (plans/recipes reference it) on DELETE → **422** `errors.library.in_use`. *(default)*
- Duplicate: source must be global published or of this org; copy goes to this org as `draft`, `created_by` = user, `copied_from_id` = source, recipes copy their `recipe_foods` (global foods stay referenced, not copied); name unchanged. Allowed with `edit_library`. *(default)*
- Favorites are per user (not per org), only on items visible in that org's library. *(default)*
- Allergens of private foods validated against `Profile::ALLERGIES` (closed values, `diet-allergies-closed-values.md`). *(default)*
- No existing food→recipe macro calculation exists (catalog macros are hand-entered); the ticket's "reuse" becomes one PORO shared by every future caller. *(default)*

## Expected behavior
- Normal: coach A creates a private recipe from foods → macros computed → visible in org A library, 404 for org B members, never in `/v1/recipes`, generators or substitutions.
- Edge: assistant POST with `status: published` → 403; coach publishes a colleague's draft → 403; recipe with another org's food → 422.
- Failure: non-member → 404; deleting a food used by a recipe → 422.

## Success criteria
- Request spec: org A coach creates recipe; org B coach gets 404 and doesn't see it in index; solo-athlete generation never picks it (regression spec for both generators).
- Policy spec for every role × action; scope specs (`global`, `library_for`); PORO spec; RSpec, RuboCop, Brakeman green.

## Architectural impact
- Affected services: backend. Referenced: `permission-matrix-single-poro.md`, `pundit-scope-first-then-authorize.md`, `diet-allergies-closed-values.md`, `unaccent-search-extension.md`. New decision: yes — "library on the catalog tables with nullable `organization_id`".

## Risks
- A missed `published` read leaking private content to athletes: grep every `Exercise./Recipe./Food.` read and cover generators + substitution with regression specs.
