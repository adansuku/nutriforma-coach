# NUTRI-057: Image styles panel (provider, model, base prompt)

## Story
As an organization owner (and as staff for global styles), I want to configure image styles — provider, model, prompts, framing, references, LoRA/style URL, seed — and preview them on a sample item, so that AI images (NUTRI-058) share a controlled visual identity.

## Scope
### In
- Enable Active Storage (additive install migration, `config/storage.yml`: Disk in dev/test, `local` Disk on a Kamal volume in production 🟡).
- Tables `image_styles` and `image_generations` (preview runs), adapter `Images::Provider` (fal.ai default, OpenAI Images, fake), price table, `ImagePreviewJob`.
- Panel `/admin/panel/settings/image_styles` (owner only, `configure_organization`) and staff `/admin/image_styles` (global styles). Preview with a sample item, estimated cost, polling card.
- Tests with the fake provider only (real providers unit-tested with an HTTP double, no network).
### Out
- Generating images for library items, approving them into `image_url` (NUTRI-058); image quota; S3 bucket; sending reference images to providers; `/v1` API.

## Closed decisions (🟡 = provisional, in AUTOPILOT.md)
- **No `/v1` API** 🟡: like NUTRI-055, screens use services directly; contract §11 notes it.
- **`image_styles`** (uuid): `organization_id` null (null = global/staff, FK), `created_by_id` → users null (nullify), `name` (1–80), `item_kind` recipe|exercise, `provider` fal|openai|fake (default fal), `model` (must be in the provider's list), `base_prompt` text (required, ≤2000), `negative_prompt` text (≤1000), `aspect_ratio` 16:9|4:3|1:1|3:4|9:16 (default 16:9, `docs/08-diseno/imagenes.md`), `style_url` (https, ≤500; LoRA weights URL or style reference), `seed` int null (0..2147483647), `active` bool default false, timestamps; `has_many_attached :reference_images` (png/jpeg/webp, ≤5 MB each, ≤4).
- **One active style per scope and kind** 🟡: partial unique indexes (org+kind where active; kind where active and org null). Saving a style as active deactivates the previous one in a transaction. `ImageStyle.effective_for(organization, item_kind)` → org active, else global active, else nil (for NUTRI-058).
- **`image_generations`** (uuid): `image_style_id` FK on_delete cascade, `organization_id` null, `user_id` null, `admin_id` null, `sample_type` Recipe|Exercise + `sample_id` uuid, `provider` (the one actually used), `model`, `prompt`, `negative_prompt`, `aspect_ratio`, `seed`, `status` queued|running|succeeded|failed, `error_code` (provider_error, sample_missing, timed_out), `estimated_cost_usd` decimal(10,4), `started_at`, `finished_at`; `has_one_attached :image`. Only previews today; NUTRI-058 reuses it.
- **Provider choice**: `Images::Provider.build(provider, env:)` → real only if its key (`FAL_KEY` / `OPENAI_API_KEY`) is set and not in test; else `Images::FakeProvider`. The generation stores the provider actually used; the UI shows «Proveedor de prueba: falta FAL_KEY». Same rule as `Ai::Client`.
- **Models and prices** 🟡 in `config/images.yml` (USD/image, provisional): fal `fal-ai/flux-lora` (default, 0.035), `fal-ai/flux/dev` (0.025), `fal-ai/flux-pro/v1.1` (0.04); openai `gpt-image-1` (0.063 medium landscape); fake `fake-v1` (0). Estimated cost shown before launching and stored on the generation.
- **fal.ai**: `POST https://fal.run/<model>` `Authorization: Key <FAL_KEY>`, `{prompt, negative_prompt?, image_size (landscape_16_9|landscape_4_3|square_hd|portrait_4_3|portrait_16_9), seed?, num_images: 1, loras: [{path: style_url, scale: 1}] only for flux-lora}` → download `images[0].url` (https). **OpenAI**: `POST /v1/images/generations` `{model, prompt (+ "Avoid: <negative>"), size 1536x1024 | 1024x1024 | 1024x1536, quality: medium, n: 1}` → `data[0].b64_json`; seed ignored. Net::HTTP behind an injectable `Images::Http` (timeouts 10 s open / 120 s read). Reference images are stored, not sent yet 🟡.
- **Fake provider**: deterministic PNG built with Zlib (no gem), size from aspect ratio (e.g. 320×180), colours from a digest of prompt+seed.
- **Prompt** (`Images::PromptBuilder`): base prompt + «Subject: …» (recipe: name + up to 5 foods by grams; exercise: name, muscle group, equipment, sport) + framing line. Only catalog text, never personal data.
- **Preview flow**: `Images::StartPreview` (permission checked by caller; sample must be in the actor's library: `library_for(org)` / global for staff; 422 if one preview of that style is already queued/running) → `ImagePreviewJob` → `Images::RunPreview` (running → attach PNG → succeeded; any provider error → failed `provider_error`, missing sample → `sample_missing`). Stale queued/running >30 min → `timed_out` in the existing sweep job.
- **Cost** 🟡: recorded per preview (`estimated_cost_usd`); monthly total shown on the styles page; no image quota yet (NUTRI-058).
- **Permissions**: panel = `configure_organization` (owner; staff in support mode as owner); coach/assistant → 403, other org → 404. New `ImageStylePolicy < OrganizationScopedPolicy`. Owner sees global active styles read-only. Staff backoffice: any signed-in `Admin` manages global styles.
- **UI**: Settings gets «Estilos de imagen» (owner only). Index: style cards (name, kind, provider·model, aspect, «Activo», last preview thumb), «Se usa ahora» per kind (own / global / none), monthly preview cost. Edit page: form + preview panel (sample select of ≤100 library items by name, cost estimate, «Generar vista previa», last 6 previews polling every 3 s while running, respects reduced motion). Reference images: multiple file field + «Quitar». Delete with confirm. Shared partials between panel and staff. All text via i18n (es, en).

## Success criteria
- Owner creates a style, launches a preview with the fake provider and sees the image in the panel (request/system spec).
- Gates green; contract/schema/vision/manual + screenshots updated; i18n es/en.

## Architectural impact
- backend only (models, `Images::*`, job, backoffice + panel views), deploy (Kamal volume, Dockerfile storage dir, env names). New decision: `context/decisions/image-provider-adapter-and-styles.md`.

## Risks
- No FAL_KEY/OPENAI_API_KEY → real adapters unit-tested with HTTP double; listed in `needs`.
- Production storage on a volume until an S3 bucket exists → listed in `needs`.
