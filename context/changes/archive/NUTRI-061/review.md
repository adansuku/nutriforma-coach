# Review: NUTRI-061

Independent factory review of PR #64 (`git diff master...HEAD`).

## Gates (run by the reviewer)
- RSpec 3459 examples, 0 failures (line coverage 98.92 %). RuboCop clean, Brakeman 0 warnings.
- Mobile: typecheck, lint and Jest (441/441) green.

## Spec compliance
- [✓] A coached client's check-in creates a `checkin_reviews` row (`proposed`), no `Adjustment` and no regeneration job, with `engine_plans` on or off (`review_hold_spec`).
- [✓] Solo athlete flow unchanged (regression specs in `review_hold_spec` and `v1/checkin_reviews_spec`).
- [✓] Inbox `/admin/panel/checkins` (pending + recently decided, nav badge) and review page (values, trends, weight, engine proposal, decision form, comment); links from the dashboard and the client file.
- [✓] Apply / modify / discard with comment; ranges validated server side; only a `proposed` review of an active link can be decided (link then review row lock, same order as check-in and unlink).
- [✓] Engine plans: the adjustment is created and the job regenerates **that** check-in's next week (`checkin_id:`). Coach plans: next 7 days scaled as one undoable `adjustment` calendar operation; completed items are left alone, also on undo.
- [✓] Unlink discards pending reviews and regenerates as a solo athlete after commit.
- [✓] Athlete API never exposes the proposal; serializer matches `mobile/src/api/checkins.ts`.

## Authorization
- Scope first (`CheckinReviewPolicy::Scope` + current organization) → 404 out of reach or another organization; assistant reads, deciding is 403; staff support mode covered by request specs.

## Database
- One additive, reversible migration (`create_table` + index + check constraint). No destructive change.

## Repo rules
- English code and comments, texts via i18n (es + en, mobile `es.ts`), API contract, schema and vision docs updated, manual chapters and screenshots added, backlog row marked and ticket moved to `tasks/done/`.
- Fixed in review: the spec was left in `context/changes/active/`; archived here.

## Suggestions (non-blocking)
1. `clients/_overview.html.erb` queries `CheckinReview` from the view and calls `policy(review).decide?` per row; small (at most the last check-ins), but it could move to the controller or `ClientOverviewQuery`.
2. With coach plans, a nutrition plan's targets are scaled when any of its meals falls in the 7-day window, even if other meals of that plan fall outside it. This is the documented provisional behaviour; revisit with the expert partner.
3. `tools/screenshots/run.sh` left 7 screenshots stale because of dev data (noted in `AUTOPILOT.md`).

## Verdict
Approve.
