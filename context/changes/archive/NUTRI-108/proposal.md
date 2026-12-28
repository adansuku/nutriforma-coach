# NUTRI-108 — The athlete can pick any configured sport

## Problem
The app's onboarding and profile edit offer a fixed list (trail, road,
strength). Sports are configurable since NUTRI-049 (`GET /v1/sports`), but a
boxing or padel athlete cannot say so.

## Closed decisions
1. The wizard loads sports from `GET /v1/sports` (active, ordered by
   `position` = most common first). Name and icon come from the API; an
   unknown icon falls back to a generic one. The fixed `SPORT` list is removed.
2. Two-column grid; a search box (accent/case-insensitive) appears when there
   are more than 8 sports.
3. Loading and error (with retry) states. A stored sport that is no longer
   listed stays selected as "current sport", so editing never blanks it.
4. Choosing a sport with `engine_supported: false` shows a hint: without a
   coach the plan is a generic strength one; with a coach, the coach's.
5. Backend, PROVISIONAL default: an athlete with **no active coach link** whose
   sport the engine can't plan gets the closest generic plan = the existing
   non-runner strength template (generic / sport-less / engine exercises only,
   injuries respected). With an active coach link nothing changes
   (`UnsupportedSport`; the coach plans). Changes the NUTRI-049 behaviour for
   coach-less athletes. `GenerateTrainingPlan.supports?(profile)` keeps meaning
   "the engine has rules for this sport".
6. Today screen: when training generation is refused with 422 (coached athlete,
   engine on, unsupported sport), keep the plan that did generate and show the
   backend's translated reason.
7. No migration: `trail`, `road`, `strength` profiles are untouched.
8. A staff-created sport is a `sports` row (config/sports.yml sync or console);
   a sports CRUD in `/admin` is out of scope.

## Out of scope
Sport-specific engine rules.

## Success criteria
- Boxing or padel can be chosen and saved in onboarding and profile edit.
- A new active sport appears in the app without code changes.
- Jest and RSpec green; user-facing text via i18n (es).
