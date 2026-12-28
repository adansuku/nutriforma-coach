# NUTRI-039: Export and print the plan as PDF (+ Sidekiq jobs)

## Story
As a coach (or an athlete), I want the plan as an A4 PDF, so that it can be printed or shared.

## Goal
`/admin/panel` exports a client's plan for a range; the athlete app opens or shares the PDF of the week.

## Context
The plan only lives on screen. Async regeneration after a check-in already exists (NUTRI-021, `first-sidekiq-job.md`): missing there are bounded retries, a stable target on retry and a clean Sentry report.

## Scope
### In scope
- PDF document (training, nutrition, shopping list), renderer, panel export (sync up to 7 days, job above), API endpoint, app button.
- Bounded retries + Sentry report for `RegenerateWeeklyPlansJob` and the new jobs. Manual chapters with a PDF capture.
### Out of scope
- Emailing the PDF, exporting blocks or templates, recipe preparation steps, long ranges from the app.

## Closed decisions
- **Prawn, not Grover**: Chromium + Node add ~1 GB to a ~976 MB image (measured), complicate CI and put a browser per export on the single VPS. `prawn` + `prawn-table`; Barlow TTF (OFL) in `backend/app/assets/fonts/pdf/`.
- `PlanPdf::Document` (reads AR, returns plain data) → `PlanPdf::Renderer` (Prawn, no AR). One document for panel and app.
- `include` = `all` (default) | `training` | `nutrition`. Range: at most 92 days in the panel, 7 in the API (422 above).
- Overlapping plans: per date and kind the covering plan is the latest `starts_on`, then `created_at` (as `ComplianceQuery`); **engine** items of the other plans are left out, coach items never are.
- A meal whose recipe holds one of the client's current allergens is printed only as "not included: contains X": no recipe, no quantities, out of totals and shopping list.
- Training rows reuse `PrescriptionSerializer` (sport metrics) and `RunSessionGuideSerializer` (engine runs may have only a guide).
- Shopping list: grams per food, per week of the range, as an annex when nutrition is included.
- `plan_exports` (additive table) holds each panel export: link, requester (null in support mode), range, include, status `queued|running|succeeded|failed`, `expires_at` (7 days), file in Active Storage. Served with `send_data` after the policy check, never through a signed blob URL.
- A short export renders inline through the same row. Long: `PlanExportJob` + in-app notice `plan_export_ready` (email off by default). `PlanExportSweepJob` (daily cron) deletes expired exports and fails stuck ones.
- Permissions: `ClientCalendarPolicy#show?` (assistant included); link scoped first → 404. Invited or archived link → back to the client's file.
- Jobs: concern `BoundedRetries`: `retry_on StandardError`, polynomial wait, 5 attempts, then `Sentry.capture_exception` + log (no second Sidekiq retry cycle). `ProcessCheckin` passes `checkin_id:` so a late retry keeps its week. `POST …/generate` stays synchronous.

## Expected behavior
- Normal: the coach picks this week, 4 weeks from this Monday or custom dates, and the content → a ready link, or a card that polls until ready plus a notice.
- Edge: empty range → 422 with a message, no file; unsupported glyphs (emoji) dropped, never a crash; several sessions a day; long notes and tables split across pages; recipe without kcal → "incomplete"; no profile; no coach.
- Failure: job exhausted → export `failed`, the card offers to try again, Sentry event.

## Expected output
A4 PDF readable in black and white: header (client, coach, organization, dates, goal), days with checkboxes, footer with generation date and "page X of Y".

## Success criteria
- 4 weeks of training + diet exported for a gym, a padel and a trail client, with their sport's metrics.
- The athlete gets the PDF of their week from the app (web: opens; phone: share sheet).
- 404 for a client out of reach or of another organization on every route (new, create, show, download).
- A check-in enqueues the regeneration and answers at once; failing jobs retry and are reported.
- RSpec, RuboCop, Brakeman, typecheck, lint and Jest green; texts in `es` i18n.

## Architectural impact
- Affected services: backend, mobile
- Referenced decisions: first-sidekiq-job, pundit-scope-first-then-authorize, staff-support-mode-actor, permission-matrix-single-poro, diet-allergies-closed-values
- Requires a new decision?: yes (Prawn over Grover)

## Verification without automated tests
- Manual flow: demo coach → client calendar → «Exportar PDF» → 4 weeks, all → open it.
- Check: PlanExportJob in the worker log · `plan_exports` row · card turns to ready, notice in the bell.

## Risks
- Slow render of long ranges: measured with 4 and 13 weeks; job above 7 days.
- New gems: dev images must be rebuilt (`bin/dev build`).
