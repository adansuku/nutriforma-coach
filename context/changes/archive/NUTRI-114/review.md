# Review: NUTRI-114

## Pre-review checks
`review-checks.sh NUTRI-114 master` exits 0, but the declared-files check did not run (BSD `awk` syntax error, see `context/gotchas/review-checks-false-pass-macos.md`). Checked by hand: every file declared in `tasks.md` is in the diff. RSpec was still running at review time, so the suite result is not part of this review.

## Spec compliance
- [✓] ≥ 10 exercises and ≥ 2 templates per active sport: 80 templates loaded in development; minimums covered by `catalog_content_spec.rb`.
- [✓] Idempotent load: unchanged templates are not written, changed ones are updated in place with `version + 1`, nothing is deleted, one transaction per loader.
- [✓] Engine untouched: YAML exercises are created with `engine_candidate: false` and `GenerateTrainingPlan` filters on it.
- [✓] Global blocks are read-only: update, destroy and in-place scale are 403 (API); the panel editor only finds own blocks (404).
- [✓] Duplicate is deep for global blocks and shallow for own ones; slots never cross organizations.
- [✗] Apply to a client: works, but shows coach-only text to the athlete (blocker 1).
- [✓] Athlete swap uses `alternative_to` in both screens.

## Conventions
- No issues. Texts go through i18n, code and comments in English.

## Decisions
- No conflicts. `global-block-templates.md` records the new one.

## Risks
- No tenancy leak found in the `Block` consumers reviewed (API, panel, pickers, apply, reapply, undo, draft nutrition).
- Rolling the migration back fails while global blocks exist (documented, no data loss).

## Content sample
All eleven template files and the ten exercise files were read. Hyrox station order, distances and Open loads match the official format as far as the reviewer knows (not checked against the rulebook). Week day order matches the descriptions; swimming metres and diet kcal add up.

## Blockers
1. `backend/app/services/calendar/block_copy.rb:29` copies a session block's `description` into `session.notes`, which the app shows as «Notas de tu entrenador» (`mobile/src/app/(app)/training/[id].tsx:195`) and the plan PDF prints. The template descriptions are written for the coach, so the athlete reads, for example, «Ajusta la altura del cajón al nivel de cada cliente» (`backend/db/catalog/templates/strength.yml:37`), «Adapta la altura de la silla y del apoyo de manos a cada cliente» (`general.yml:22`) or «Reduce las repeticiones si la clase es en grupo» (`padel.yml:8`). It happens when applying a template directly and when applying an unedited duplicate, which keeps the description.

## Suggestions
- `backend/app/controllers/v1/exercises_controller.rb:11`: `?alternative_to[]=<id>` makes `find` return an Array and the query fails with a 500. Use `params[:alternative_to].to_s`.
- `backend/app/services/apply_substitution.rb:59`: the server accepts any published global exercise and `GET /exercises?muscle_group=` still lists the unreviewed ones, so «unreviewed content never enters an engine plan» only holds for the updated app. Enforce it or soften the comment in `exercises_query.rb` and the API contract.
- `backend/db/catalog/exercises/cycling.yml:92`: «Sube un piñón antes de levantarte» reads as an easier gear; before standing it should be a harder one («Mete un piñón más duro»).
- `backend/db/catalog/exercises/padel.yml:73`: «Impacta al lado de la bola» says to hit beside the ball; «Golpea la bola por un lado».
- `backend/db/catalog/templates/padel.yml:15,31,32`: row notes addressed to the coach also reach the athlete.
- `backend/db/catalog/templates/boxing.yml:104`: «Alterna días intensos y técnicos», but conditioning (Saturday) follows sparring (Friday).
- `docs/manual/entrenador/plantillas.md:38,80`: there are no `meal` templates, so filtering by «Comida» is empty; the diet week is not mentioned; duplicating a day makes one copy, not several.
- Short times in sports measured in minutes open in the editor of a copy as «0.42» min (25 s plank, `strength.yml:33,140`; 20 s points, `padel.yml:78`). Existing editor behaviour, now visible in the templates.
- If staff retire an exercise used by a template, the template stays published and its copy cannot be saved until that row is removed (`Blocks::ReplaceExercises` requires published items).

## Verdict
✗ Needs fixes

## Resolution (orchestrator, after the review)

Verdict after the fixes: ✓ Ready for /nova-wrap

- **Blocker fixed.** A global template's description no longer becomes session notes, and session copies lose it (`BlockCopy`, `DuplicateBlock`), with a regression spec.
- Fixed as well: `alternative_to[]` (404 instead of 500), the claim about substitutions, the cycling and padel steps, padel notes addressed to the athlete, the order of the advanced boxing week, the manual chapter.
- Not changed, noted in `AUTOPILOT.md`: short times shown as decimal minutes in the editor, retired exercises inside a coach's copy, substitutions not enforced on the server.
