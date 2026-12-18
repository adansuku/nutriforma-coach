# Review: NUTRI-039

Scope: `git diff master...HEAD` (working tree clean), without binary images and lockfiles.

## Pre-review checks
- `review-checks.sh NUTRI-039 master` exits 0, but only "Diff is non-empty" is a real check: the
  declared-files check was skipped (BSD `awk` syntax error, see
  `context/gotchas/review-checks-false-pass-macos.md`) and the root has no lint/test script.
- Declared files checked by hand: all in the diff except `backend/app/models/user.rb`. Not needed:
  `requested_by` is nullified by its FK and the exports go with `CoachClient` (`dependent: :destroy`).
- Full gates (RSpec, RuboCop, Brakeman, Jest, e2e) were reported green by the caller and not repeated.
  Six throwaway probes of the document and renderer were run from outside the repo (results below).

## Spec compliance
- [✗] Document and renderer: content, overlap rule, allergens, totals, per-serving quantities and
  shopping list match the closed decisions. One defect: some characters inside numbers are dropped and
  the printed prescription changes (blocker 1).
- [✓] 4 weeks for gym, padel and trail with their metrics: `PrescriptionSerializer` per session sport,
  `RunSessionGuideSerializer` for engine runs; covered by `plan_exports_acceptance_spec.rb`.
- [✓] Athlete's PDF from the app: `GET /v1/plans/pdf` as in the fixed contract (7 days, `X-Time-Zone`,
  422/401), new tab on web, share sheet on the phone.
- [✓] 404 out of reach or in another organization on new, create, show and download: link scoped first,
  then `ClientCalendarPolicy#show?`, and the export found through its link. Inactive link → client file.
- [✓] Check-in enqueues and answers at once, with `checkin_id:`; `BoundedRetries` ends after 5 attempts
  with one Sentry report (the installed sentry-rails does not report handled retries by default).
- [✓] Export lifecycle: inline up to 7 days, job above, notice, 7-day expiry, sweep, retry from the card.
- [✓] User-visible texts through i18n (`plan_pdf.*`, `panel_plan_exports.*`, mobile `pdf.*`).

## Conventions
- No issues: thin controllers, services and plain data, code and comments in English, no dead code or
  leftover prints. Each new class has its spec.

## Decisions
- No conflicts. Checked: `first-sidekiq-job` (week from the check-in), `pundit-scope-first-then-authorize`,
  `permission-matrix-single-poro`, `staff-support-mode-actor` (`panel_author` nil, `audit_resource`),
  `diet-allergies-closed-values`, `plan-calendar-in-backend-tz-header`,
  `run-session-guide-computed-on-read`. The new decision is recorded in `plan-pdf-with-prawn.md`.

## Risks
- Safety net of `tasks.md` in place: additive table, enqueue arguments, notification catalog and account
  deletion covered by specs.
- A panel PDF is a snapshot for 7 days: an allergy declared after it was made is not in that file. Its
  footer carries the generation date.
- Probed without problems: 2000-character notes, 1000-character exercise and meal notes, 25 ingredients
  (tallest row 540 pt of a 752 pt page), unbroken 300-character text, zero servings.

## Blockers (round 1, fixed in round 2)
1. **Dropped characters join the numbers around them and print a different prescription** —
   `backend/app/services/plan_pdf/fonts.rb:28` (`clean`). A character the fonts lack is removed with
   nothing in its place. That is right for an emoji, but it also removes the non-breaking hyphen (U+2011),
   the figure dash (U+2012) and the arrows (→ ← ↑ ↓ ↔).
   - Failure scenario (reproduced): a coach pastes reps `8‑12` with a non-breaking hyphen, as text copied
     from Word or an AI chat often has, with intensity `RIR 2→1` and the note
     `Sube RPE 7→8, tempo 3‑1‑1`. The PDF prints `4 × 812`, `RIR 21`, `Sube RPE 78, tempo 311`. The
     panel and the app show the right text, so nobody is warned and the athlete trains from the sheet.
   - Fix: map the known ones before filtering (U+2011/U+2012/U+2015 → `-`, arrows → `->` or `–`) and
     replace any other unsupported character with a space instead of nothing (the squeeze of spaces is
     already there). Add a regression spec with these strings.

## Suggestions (round 1, see round 2)
1. `backend/app/services/plan_exports/create.rb:50` — asking again for the same range while one is
   queued or running returns that one, even if the plan changed since. Scenario (the reuse was
   reproduced): the coach exports 4 weeks, the render fails once and waits to retry, or has already read
   the plan; they fix a session and export again; they get the first export, which may lack the fix, with no
   sign of it. Reuse only `queued` exports, or compare with the plan's last change.
2. `backend/app/services/plan_pdf/header_section.rb:15` — a name in a script the fonts lack (Cyrillic,
   Chinese, Arabic) prints as nothing. Reproduced with `Дмитрий Иванов`: no client in the header or footer;
   a recipe `Борщ` becomes `· 1 ración`. Fall back to a transliteration or, for the client, the email.
3. `backend/app/services/plan_pdf/format.rb:25` — amounts under 0.05 g print as `0 g` (reproduced: 0.1 g of
   salt in a recipe for 4). Print `< 0,1 g` or the "al gusto" label.
4. `context/services/backend.md:1032` names the screen `cliente-pdf-semana`; in `screens.json` it is
   `cliente-hoy-pdf`.

## Round 2
Scope: commit `fc7ef0a` and the working-tree change in `context/services/backend.md`, nothing else.
RSpec was not run here (the full suite was using the test DB); checked by reading the code and with a
read-only runner script in the development environment.

- [✓] Blocker 1, fixed: `Fonts.clean` now replaces instead of removing. Checked: `8‑12` → `8-12`,
  `RIR 2→1` → `RIR 2->1`, `3‑1‑1` → `3-1-1`, `60↔70` → `60<->70`, `70↑80` → `70 80`, `5🔥6` → `5 6`,
  `1⅓` → `1 1⁄3`. The new `<` and `>` are still escaped in table cells. Regression spec: `fonts_spec.rb`.
- [✓] Suggestion 1, fixed: only a `queued` export is reused; a `running` one gives a new export
  (`create_spec.rb`).
- [~] Suggestion 2, partly: a name in another script prints as `?????` instead of blank, so the loss is
  visible. No transliteration or email fallback; acceptable, the spec allows unsupported glyphs to be lost.
- [✓] Suggestion 3, fixed: 0.025 g prints `0,03 g` (`format_spec.rb`).
- [✓] Suggestion 4, fixed: `cliente-hoy-pdf` in `context/services/backend.md` (not committed yet).

No new findings. Blockers left: none. The full suite must end green before `/nova-wrap`.

## Verdict
✓ Ready for /nova-wrap
