# NUTRI-056: AI generation of sessions, diet days, weeks and programs

## Story
As a coach (owner/coach/assistant), I want to ask the AI for a whole block («programa de 8 semanas de trail para 50 km, 4 días»), so that I get an editable draft built from my library and only review, edit and publish it.

## Scope
### In
- Block kinds in `ai_generations.kind`: `training_session`, `training_week`, `training_program`, `nutrition_day`, `nutrition_week` (`AiGeneration::BLOCK_KINDS`, `count` always 1). Organization only: staff/global blocks don't exist (blocks.organization_id NOT NULL) → `kind` error without organization.
- Brief (extends `Ai::Brief`): sport (required for training), goal, level, equipment, `weeks` (program 2–16, default 4), `days_per_week` (week/program 1–7, default 3), `session_minutes` (15–240, optional), `injury_areas` (⊆ `Rules::InjuryZoneMap::ZONES` keys), diet, excluded_allergens, `kcal` (nutrition, `Nutrition::BlockTarget::KCAL_RANGE`), `meals_per_day` (nutrition 2–6, optional), `client_id` (optional), notes.
- Optional client (`Ai::ClientFacts`): an active `coach_clients` link inside the actor's policy scope (otherwise `client_id` error). Merged into the stored brief: injury areas ∪ client injuries (known zones), allergens ∪ client allergies, diet ∪ client diet_prefs, kcal ← brief or the client's latest `nutrition_plans.target_kcal`, blank sport/level/equipment/days_per_week ← profile. The client's name/email are never sent to the model.
- The AI picks existing **published library** items by id; new items only if missing (≤ 5 exercises or ≤ 5 recipes), saved as drafts with `ai_origin` through the NUTRI-055 validators.
- Post-validation with the rules engine before saving; whole tree saved in one transaction as `draft` blocks with `source: "ai"`.
- UI in `/admin/panel/ai` (form + result card «Revisar» with warnings, «Abrir en el editor»), «Generar con IA» on `/admin/panel/blocks`, «IA» badge on AI blocks (list + editor). Tests with the fake client.
### Out
- Applying the generated block to a client calendar (done from the calendar, NUTRI-053), sport `metrics` per row (generic columns only), `meal` blocks, staff/global blocks, images (NUTRI-057/058), regenerate/compare versions, quota UI, `/v1` API.

## Closed decisions (🟡 = provisional, in AUTOPILOT.md)
- **Model** 🟡: block kinds use `AI_BLOCK_MODEL`, default `claude-sonnet-5-5` (vision: sonnet for full programs); items keep `AI_MODEL`. `Ai::Config.model_for(kind)`.
- **Candidates**: exercises = `Exercise.library_for(org).published`, sport = brief sport or nil, minus muscle groups of `InjuryZoneMap.for_areas(injury_areas)` (R11), `equipment: home` drops `gym` exercises; max 200 by name. Recipes = library published `with_allergens`, kept by `Rules::RecipeFilter(diet, forbidden allergens)`, kcal > 0; max 150. Foods for new recipes = `Ai::CandidateFoods` (max 120).
- **Output schema** (one shape, unused lists empty): `name, description, new_exercises[{ref,…exercise fields}], new_recipes[{ref,…recipe fields, meal_type}], sessions[{ref,name,session_type,exercises[{item,sets,reps,duration_seconds,distance_m,intensity,rest_seconds,rounds,notes}]}], days[{ref,name,meals[{item,servings,meal_type,time}]}], weeks[{ref,name,slots[{day_offset,ref}]}], program[week_ref]`. `item` = a candidate id or a `new_*` ref. Limits 🟡: ≤ 12 sessions, 1–12 exercises/session, ≤ 6 distinct weeks, ≤ 7 days, 1–12 meal rows/day.
- **Hard rules → row dropped** (logged in `rejected` with reason, status `partial`): unknown item (`unknown_item`), exercise of an excluded muscle group (`injury`, R11), recipe with a forbidden allergen (`allergen`) or off-diet (`diet`), prescription out of range (`invalid_prescription`: sets 1–10, rest ≤ 600 s, duration ≤ 4 h, distance ≤ 100 km, servings 0.25–10), red line text (`red_line`), new item invalid (NUTRI-055 reasons).
- **Hard rules → generation failed `invalid_output`**: empty root, a session/day left with no rows, a week with no slots, `program` length ≠ brief weeks, day_offset outside 0–6, two days on one nutrition-week day, unknown refs, red line in the root name/description.
- **Soft rules → `warnings`** (saved, shown in «Revisar»): `volume_jump` (program week volume = sets + minutes rises > `training.weekly_volume_increase_max` vs previous week), `sets_above_level` (sets > `strength_by_level[level].sets.max`), `days_per_week_mismatch`, `kcal_off_target` (> 5 % after scaling, or no kcal to scale).
- **kcal**: the backend, not the model, hits the target: each day's servings scaled with `Nutrition::ScaleServings` to `kcal`, `target: { kcal }` set on days and week.
- **Saving** (`Ai::SaveBlockPlan`): one transaction — new items (`Ai::SaveDraft`), referenced sessions/days, weeks, root via `Blocks::SaveBlock.create(source: "ai")`, all `draft`, `created_by` = requester (nil in support mode). Unreferenced sessions/days are not saved. Any `RecordInvalid` → rollback, failed `invalid_output`.
- **Tables (additive)**: `ai_generations.block_id uuid null` (FK blocks, on_delete nullify), `ai_generations.warnings jsonb default []`; kind check constraint widened. `item_ids` = new library drafts (`item_model` Exercise for training kinds, Recipe for nutrition).
- **Permissions**: unchanged `generate_ai`; blocks are drafts (`edit_library :draft` fits assistants); client restricted by scope. Notify `generation_done` adds `block_id`.
- **«Revisar diferencias»** 🟡: the result card lists the differences with the brief (warnings), reused vs new items and dropped rows; editing happens in the existing block editor.

## Success criteria
- With the fake client, a 4-week `training_program` brief produces a draft program with 4 week slots (day_offset 0/7/14/21), weeks with sessions, sessions with library exercises; `GET /admin/panel/blocks/:id/edit` renders it (request spec).
- Injured knee → no `legs` exercise in any session; gluten_free day → no gluten recipe; kcal 2200 day → totals within ±2 %.
- Gates green; contract §11, schema, vision, decision, manual + screenshots updated; texts via i18n (es, en).

## Architectural impact
- Services: backend (Ai::*, migration, panel views). New decision: `context/decisions/ai-block-generation-plan.md`.

## Risks
- Real model may return weaker plans than the fake → hard/soft split keeps drafts usable; needs a real-key check (listed in `needs`).
- Large prompts (200 exercises / 150 recipes + 120 foods) → caps, short rows (`id | name | …`).
