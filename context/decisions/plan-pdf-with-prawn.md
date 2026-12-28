# Plan PDF rendered with Prawn, not Grover (HTML to PDF)

**Date**: 2026-12-18

## Context
NUTRI-039 exports a client's plan as an A4 PDF (training, diet, shopping list) from
the coach panel and the athlete app. The docs had foreseen Grover (Chromium via
Puppeteer) or Prawn without choosing. Everything runs on a single VPS with Docker.

## Decision
`prawn` + `prawn-table` (pure Ruby), Barlow TTF (OFL) in
`backend/app/assets/fonts/pdf/`. Two layers: `PlanPdf::Document` reads
ActiveRecord and returns plain data; `PlanPdf::Renderer` draws it with Prawn and
knows nothing about AR. One document for the panel and the app.

## Alternatives considered
- **Grover (Chromium + Node)**: HTML + CSS layout, easier page breaks.
  - Pros: layout in a template language the team knows.
  - Cons: measured +1007 MB over a ~976 MB image; Node and a browser to install in
    the image and in CI; one browser process per export on the single VPS.

## Consequences
- The layout is written by hand in Ruby (canvas, blocks, table splitting, glyph
  fallback: unsupported glyphs such as emoji are dropped).
- `prawn` is pinned to 2.4: Prawn 2.5 declares `bigdecimal`, but its `ttfunk`
  pins `bigdecimal` 3 and the app runs on 4. 2.4 also needs the `matrix` gem.
- Dev images must be rebuilt after pulling (`bin/dev build`).
- Long ranges render in `PlanExportJob` (Sidekiq), short ones inside the request.

> Related: `first-sidekiq-job.md` (retries and sweep in the same ticket).
