# NUTRI-026 — Recipe and exercise detail in the app (spec)

Classification: feature. Reads docs/11-plataforma-entrenador/vision.md: athlete app stays athlete-only; no coach screens in mobile.

## Findings
- `GET /v1/recipes/:id` exists (list fields + base_servings, fiber_g, foods[]) but omits `instructions` (column exists).
- `GET /v1/exercises/:id` exists but `exercises` has **no instructions column**; only video_url/image_url.

## Decisions (🟡 provisional)
- Additive migration: `exercises.instructions` (text, nullable). Stored as free text, one step per line; the app splits on newlines into numbered steps (same for recipes). No data migration, nothing destructive.
- API: `RecipeSerializer.detail` adds `instructions`; new `ExerciseSerializer.detail` = list fields + `instructions` (list unchanged, so the catalog list stays light). `GET /v1/exercises/:id` uses detail. Contract + schema docs updated.
- Backoffice: `instructions` textarea in the exercise forms (global admin + coach library), permitted param, i18n label. Library API `PERMITTED` for exercises gets `instructions` too if it has a PERMITTED list.
- Mobile: two new stack-style routes in `(app)`: `recipe/[id]` (query `servings`) and `exercise/[id]` (query `sets`,`reps`,`rest`,`notes` not needed: values come from the plan row via params `sets`, `reps`). Entry points: "Ver receta" link on each meal card in nutrition detail; exercise name tap / "Ver cómo" link on each exercise row in training detail.
- Recipe screen: photo, kcal + macros per serving (as the recipe stores them), servings badge, ingredients with quantities scaled by `meal.servings / recipe.base_servings` (grams; household unit not converted), numbered steps in large text, microbiota/tags chips, "Cambiar" button opening the existing SubstitutionSheet flow (only when the meal allows substitutions). Because the substitution lives in the list screens, the detail screen receives `mealId` and does the substitute call itself via the shared sheet, then goes back.
- Exercise screen: image (+ "Ver vídeo" button opening `video_url` with Linking), muscle group, material, steps, today's sets/reps, "Cambiar" same as above.
- Empty states: no image → PhotoCard placeholder; no video → no button; no instructions → i18n "Sin instrucciones todavía"; 404 → not-found text.
- Out: AI generation of instructions/images; in-app video player.

## API contract change
- `GET /v1/recipes/:id`: + `instructions: string | null`.
- `GET /v1/exercises/:id`: + `instructions: string | null`.
