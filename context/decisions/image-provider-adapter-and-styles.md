# Image generation: provider adapter, styles at two levels and previews

**Date**: 2026-12-18

## Decision
AI images (NUTRI-057, used by NUTRI-058) go through `Images::Provider`:
`FalProvider` (fal.ai, default: pay per image, FLUX models with a style LoRA),
`OpenaiProvider` (OpenAI Images) and `FakeProvider` (a deterministic PNG built
with Zlib). A real provider is used only when its key (`FAL_KEY`,
`OPENAI_API_KEY`) is set and not in test; otherwise the fake runs and the
generation records the provider actually used, so the UI can say so. Models
and per-image prices are a provisional table in `backend/config/images.yml`.

The visual identity lives in `image_styles`: one table for global styles
(`organization_id` NULL, staff) and organization styles (owner,
`configure_organization`), with at most one active style per scope and item
kind (partial unique indexes). `ImageStyle.effective_for(org, kind)` picks the
organization's active style, then the global one. A preview on a sample
library item runs as a job (`image_generations`), stores the composed prompt,
seed and estimated cost, and attaches the image with Active Storage (Disk on a
Kamal volume until an S3-compatible bucket exists).

## Alternatives considered
- **Calling the provider inline from the controller.** Image calls take
  seconds to minutes; a job with a polling card keeps requests short and lets
  the sweep time out lost runs.
- **Free-text model names.** Without a known model there is no cost estimate;
  a closed list per provider keeps the estimate honest. Adding a model is a
  one-line config change.
- **Separate tables for global and organization styles.** Same fields and the
  same preview flow; a nullable `organization_id` mirrors the library tables
  (`library-on-catalog-tables.md`).
- **Storing generated images as URLs from the provider.** fal.ai URLs expire;
  the bytes are copied into Active Storage.

## Consequences
- Development and CI never call a paid API; real adapters are unit-tested with
  an HTTP double only, so the first real call happens when the owner adds a key.
- Reference images are stored but not sent to any provider yet (provisional).
- Image cost is recorded per preview; there is no image quota until NUTRI-058.
- Active Storage's direct upload endpoint is disabled (404): uploads only go
  through the validated forms.
