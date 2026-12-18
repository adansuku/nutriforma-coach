# NUTRI-055: AI generation of exercises and recipes for the library

## Story
As a coach (owner/coach/assistant) or staff, I want to generate exercises and recipes from a brief with AI, so that I fill my library fast and only review, edit and publish.

## Scope
### In
- Gem `anthropic`; adapter `Ai::Client` (`Ai::AnthropicClient` real, `Ai::FakeClient` in test and in dev without `ANTHROPIC_API_KEY`); configurable model.
- Structured output (JSON schema) validated in backend → draft Exercise / Recipe (foods + macros recomputed in backend). Nothing is saved without validation.
- Sidekiq job, generation status, `ai_usages` (tokens + estimated cost), monthly quota per organization.
- Panel `/admin/panel/ai` («IA», replaces «Próximamente») + «Generar con IA» from both library tabs; results link to the existing library editors (review, edit, publish).
- Staff: `/admin/ai_review` gains a generate form for global content and quick «Publicar» / «Descartar» on the AI drafts queue.
- Clinical red lines in the system prompt and as validation. Tests only with the fake client.
### Out
- Blocks (NUTRI-056), images (NUTRI-057/058), per-client brief, owner UI to edit the quota, public API endpoints.

## Closed decisions (🟡 = provisional, in AUTOPILOT.md)
- **No `/v1` API** 🟡: coach screens live in `/admin` and use services directly (vision); the app is athlete-only. Contract §11 notes it.
- **Tables (additive)**: `ai_generations(id uuid, organization_id null [null = staff/global], user_id null, admin_id null, kind exercise|recipe, count 1–10, brief jsonb, status queued|running|succeeded|partial|failed, model, item_ids uuid[] default [], rejected jsonb default [], error_code, started_at, finished_at, timestamps)`; `ai_usages(id uuid, organization_id null, ai_generation_id null FK nullify, model, input_tokens, output_tokens, cost_usd decimal(10,6), created_at)`; `organizations.ai_monthly_token_limit integer null` (null → default).
- **Brief**: kind, count (1–10, default 5), sport (from `sports`), level, equipment (exercises); goal (free text ≤200); diet (`Profile::DIET_PREFS`), excluded allergens (`Profile::ALLERGIES`), meal_type (`Recipe::MEAL_TAGS`) for recipes; notes ≤500. Validated by `Ai::Brief` (PORO).
- **Model** 🟡: `AI_MODEL` env, default `claude-haiku-5-5` (vision). Price table in `config/ai.yml` (USD/MTok: haiku-5-5 0.10/0.50, sonnet-5-5 2/10, opus-5-5 4/20); unknown model → cost 0 + log.
- **Real client**: `client.messages.create(model:, max_tokens: 16000, system_:, messages:, output_config: { format: { type: "json_schema", schema: } })`, parse the first text block as JSON; usage from `message.usage.input_tokens/output_tokens`; `stop_reason == :refusal` → `failed` with `error_code: refused`. Unit-tested with a stubbed SDK client (no network).
- **Recipes use real foods**: the prompt lists candidate foods (`Food.library_for(org).published`, or global published for staff) already filtered by excluded allergens and by gluten_free (no `gluten`) / lactose_free (no `lactosa`), max 200; the model returns `food_id` + grams. Validator rejects unknown/filtered food ids, grams outside 1–1000, 1–15 ingredients, base_servings 1–12, any ingredient allergen in the excluded set or contradicting the diet tag. Macros = `Nutrition::RecipeMacros` (same as `Library::RecomputeRecipeMacros`, also for global AI recipes). Requested diet tags + meal_type are set on the recipe by the backend.
- **Vegetarian/vegan** 🟡: foods have no diet tags, so the backend can't prove them; tag is set from the brief, prompt enforces it, coach review is the check.
- **Exercises**: validator checks type ∈ `Exercise::TYPES`, level ∈ `LEVELS`, sport = brief sport, metrics ⊆ `Sport.metrics_for(sport)`, name 1–120 chars; fields = existing columns only (name, type, muscle_group, equipment, sport, level, metrics); no new column.
- **Clinical red lines**: system prompt forbids diagnosis, low-FODMAP, treating/curing disease, interpreting microbiota tests; `Ai::RedLines` rejects items whose text matches a banned-term list (FODMAP, SIBO, SII/IBS, diagnos*, cura/curar, tratar enfermedad…) — rejected items go to `rejected` with reason.
- **Items**: saved via `Library::SaveItem.create` (org) or directly as global (staff), `status: draft`, `created_by` = requester (nil for staff), `ai_origin: { generation_id, model, prompt_version, generated_at }`. Name collision allowed.
- **Status**: all valid → `succeeded`; some → `partial`; none / client error / refusal / quota → `failed` (`error_code`: `quota_exceeded`, `refused`, `invalid_output`, `client_error`). No extra retry: the SDK already retries transport errors.
- **Quota** 🟡: monthly tokens (input+output) per organization, default `AI_MONTHLY_TOKEN_LIMIT` = 2 000 000. Checked before enqueue (form error) and again in the job. Staff/global generations have no quota but are recorded.
- **Permissions**: `generate_ai` cell (owner/coach all, assistant :draft — items are always drafts, so assistant generates too). New `AiGenerationPolicy`: index/create = `generate_ai`; show = same org (404 otherwise). Publishing stays with `LibraryItemPolicy`. Support mode works as owner.
- **Notify**: on finish emit `generation_done` to the requesting user (coach) — the kind already exists in `NotificationCatalog`.
- **Panel UI**: form + usage meter («X de Y tokens este mes»), list of last 20 generations; a running generation polls via Turbo frame every 3 s (Stimulus, stops when finished; respects reduced motion). Each result shows its drafts with links to the library editor and rejected reasons. Library items with `ai_origin` show an «IA» badge.

## Success criteria
- With the fake client, generating 5 gluten-free recipes creates 5 valid drafts tagged `gluten_free`, none with a `gluten` food, with computed macros (spec).
- Gates green; contract/schema/vision/manual + screenshots updated; all texts via i18n (es, en).

## Architectural impact
- Services: backend (models, services `Ai::*`, job, backoffice + panel views). New decision: `context/decisions/ai-generation-adapter-and-validation.md`.

## Risks
- Real API never exercised here (no key) → adapter unit-tested with SDK double; key listed in `needs`.
- Dev worker not running → generations stay `queued`; documented in manual.
