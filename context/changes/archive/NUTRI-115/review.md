# Review: NUTRI-115

Scope: `git diff master...HEAD` without `docs/manual/img` (three captures were opened), plus the uncommitted doc tweaks. The specs added to the working tree while this review ran were only skimmed. `review-checks.sh` had already passed, as reported by the caller; it was not run again, nor was the full RSpec suite.

## Spec compliance
- [✓] `gym` first in `GET /v1/sports`, the app and the panel selects: `config/sports.yml`, position 1; all the selects use `Sport.active.ordered`.
- [✓] Shared content: every query that filters exercises or blocks by sport uses `Sport.content_keys` (API, library, blocks/templates, AI candidates, staff filter, image batches, `BlockChecks`). The block picker JS/ERB delegates to `Library::ExercisesQuery`. No other branch by sport was found that misses gym: the engine, MET and macros treat it as strength, and the mobile app only branches by sport in the goal screen.
- [✓] Demo: 7 clients, each with a published week template of their sport; retired accounts are kept by `demo:seed` and removed by `demo:clear`.
- [✓] Goal screen: waits for the sport at most 1.5 s, never reorders afterwards, and a failed profile does not block it.
- [✓] `manual.cliente` has a gym session today: `ensureTrainingPlan` generates a new week when today has none.
- [✗] Running-only wording in the manual: one leftover in the captures of a gym client (Risks, 1). Not an acceptance criterion.
- [ ] Task 8 (coverage audit and full gates) is still open in `tasks.md`.

## Conventions
- No blocking issues. Visible texts go through i18n, and code and comments are in English.

## Decisions
- No conflicts with `sports-catalog-table-i18n-names` or `global-block-templates`.
- Pending for `/nova-wrap`: the new decision on content shared between sports (the proposal requires it), and the `AUTOPILOT.md` note the ticket asks for. `context/services/backend.md:254` and `:766` still say 10 sports.

## Risks
1. `tools/screenshots/seed.mjs:776`: the review of Nuria Gil (gym) is only decided when its status is not `modified`. On a DB seeded before this ticket, the old comment stays: `cliente-checkin-revisado-mobile.png` and `entrenador-checkin-decidido-desktop.png` still say «…llegues fresca a la tirada del domingo».
2. `tools/screenshots/seed.mjs:715`: the new comment says «la sesión pesada del jueves», but Thursday in «Semana base» is «Movilidad» (`seed.mjs:529`, offset 3). A fresh DB captures a comment that contradicts the calendar.
3. `tools/screenshots/seed.mjs:806` (pre-existing): `mondayOf` uses the machine's zone and `isoToday` uses Madrid. On a machine in WET, on Sunday from 23:00 to 24:00, Madrid is already on Monday: `days.find(...)` in `ensurePlannedClient` is undefined and the seed crashes; `thisMonday` is also a week behind.
4. `docs/manual/entrenador/panel.md:189`: says the retired clients «se quedan como estaban». `demo:seed` destroys the old organization, so they keep account, plans and check-ins but lose their coach link, conversation and reviews.

Checked without problems: `Demo::SeedCoachOrganization`, `ClientInactivityJob` and `Demo::SeedAthlete` were run in the test DB (rolled back) with the clock on Monday 00:30 and 08:00, Tuesday, Wednesday, Thursday, Friday 20:00, and Sunday 05:00 and 23:30. Every run gave 8 plans per client with the expected sessions per week, 3 pending reviews, no rows in the future and a single inactivity notice. The cleanup only looks up fixed demo emails and the organization the demo owner owns, and the rebuild is now a single transaction. `seed.mjs` was reviewed by reading, not executed.

## Blockers
- None.

## Suggestions
- Risk 1: treat a decided review with another comment as stale (new check-in and decision), then regenerate those captures (also `cliente-checkin-revisado-desktop.png`).
- Risk 2: name a day that matches «Semana base», or no day.
- Risk 3: derive Monday from `isoToday()`.
- Risk 4: say that they are left without a coach.
- `docs/manual/cliente/hoy.md:158`: the caption says the run is «ya hecha», but `ensureRunSession` prefers a run not done yet. Álex's runs are on Monday and Tuesday, so captures taken on those days will not match it.
- `entrenador-ficha-sesiones-desktop.png` lists «Acondicionamiento» twice on 19 December and «Movilidad» twice on the 17th. Probably leftovers in the development DB from an earlier `replace`; not confirmed.

## Verdict
✓ Ready for /nova-wrap

## After the review
Risks 1-4 and the caption were fixed; the affected captures were regenerated. The duplicated sessions are leftovers of this ticket's first seed run in the development DB (see `AUTOPILOT.md`).
