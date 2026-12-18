# Item images: drafts in `image_generations`, permanent blob URL on approval, budget in USD

**Date**: 2026-12-18

## Decision
Images of recipes and exercises (NUTRI-058) reuse the `image_generations`
table of the style previews, with additive columns (`purpose` preview|item,
`batch_id`, `review_status` pending|approved|discarded, `variation_note`,
`attempts`, `reviewed_at`). A finished item generation is a **draft**
(`review_status: pending`): the item is not touched. `Images::Approve` writes
`image_url` as the permanent absolute blob URL (`rails_blob_url`),
`image_origin: "ai"` and `image_credit`, and the previous image is never
deleted. The image budget is per organization and month **in USD**
(`organizations.image_monthly_budget_usd`, default 5.00 from
`config/images.yml`), summing queued + running + succeeded generations; each
finished one also writes an `ai_usages` row (`image_generation_id`, 0 tokens).

## Alternatives considered
- **A separate `item_images` table.** Same provider, prompt, seed, cost and file
  as a preview; a second table would duplicate `RunGeneration`, the sweep and
  the polling card. `purpose` and `review_status` are enough.
- **Writing `image_url` on success and undoing on discard.** The item would
  change before anyone reviewed it, and a batch of 50 would swap photos on
  published recipes. Drafts keep "not approving = keep the old image".
- **Storing the Active Storage path or a signed URL in `image_url`.** Signed
  URLs expire and the athlete API serializes `image_url` as a plain string; the
  permanent `rails_blob_url` keeps the API unchanged (no new contract).
- **Counting images in the token quota.** Images have no tokens and their price
  per model differs widely; a USD budget compares real cost and leaves the AI
  text quota (`Ai::Quota`) untouched.

## Consequences
- No `/v1` endpoints and no mobile change; the athlete sees the image once
  approved.
- Approval needs update permission on the item, so an assistant never replaces
  the image of a published item.
- Budget (5 USD), batch cap (50) and retries (2 × 30 s) are provisional.
- The blob URL depends on `action_mailer.default_url_options` (the public
  host); changing the host breaks the stored URLs of approved images.
- A style that drew item images cannot be deleted, only deactivated: deleting
  it would purge the files behind approved `image_url`s and give their cost back
  to the month's budget. It is still destroyed along with its organization.
- Style previews spend the same budget and stop when it runs out.
- Rolling back is additive-only: the new columns can be dropped without
  touching existing previews.
