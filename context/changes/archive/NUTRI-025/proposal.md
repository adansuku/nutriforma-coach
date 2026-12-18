# NUTRI-025 — Streak and compliance in Progress

Classification: feature. Builds on NUTRI-024 (`completions`). No schema change.

## "Fulfilled day" rule (PROVISIONAL — pending validation with the expert partner)
For each calendar date D (user's plan windows: `starts_on + (day-1)`; when plans overlap, the latest `starts_on`, then `created_at`, covers the date — same as `ClientCalendarGrid`):
- **Training day**: the covering training plan has ≥1 non-`rest` session on D. Fulfilled when ALL of them are completed.
- **Rest/nutrition day**: no non-rest session on D but the covering nutrition plan has meals on D. Fulfilled when ≥ `MIN_MEALS` (2) meals are completed, or all of them if fewer than 2 are planned.
- A training day needs nothing from meals (the workout is the commitment).
- **No-plan day**: neither → `none` (neutral: doesn't count, doesn't break).
- Today not yet fulfilled is `pending` (never breaks the streak). Dates after today are `future`. Past unfulfilled planned days are `missed`.

Dates come from the plan (`starts_on + day - 1`), so completing late still counts for the planned day; completions of a plan that no longer exists are ignored. A week regenerated in place (profile/injury change) keeps what was completed before: completions of replaced items count for their `plan_id` + `day`.

**Streak** = consecutive `fulfilled` days ending today (or yesterday if today is `pending`); `none` days are transparent; a `missed` day stops it. It is not limited by the 8-week window (which slides every Monday); technical cap 365 days.

**Weekly compliance** (ISO weeks Mon–Sun, last 8 incl. current): `percent = fulfilled / planned × 100` rounded, counting only planned days ≤ today (today counts only if fulfilled). `percent` is `null` when planned = 0 (no invented figures). `workouts_done`/`workouts_planned` = non-rest sessions completed/planned that week (planned = the whole week, done = completed).

## API (additive) — `GET /v1/progress`
Adds a `compliance` key (always the last 8 weeks up to the user's today; independent of `from`/`to`):
```
"compliance": {
  "streak": 5,
  "week": [ { "date": "2026-12-14", "status": "fulfilled|missed|pending|none|future" } ×7 ],  // current Mon–Sun
  "weeks": [ { "week_start": "2026-10-26", "planned_days": 5, "fulfilled_days": 4, "percent": 80,
               "workouts_planned": 3, "workouts_done": 3 } ×8 ],  // oldest → newest
  "workouts_done": 21,       // total over the 8 weeks
  "has_data": true           // false when no planned days at all in the window
}
```

## Code
- `Rules::Compliance` — pure PORO (no Rails): input day facts `{date, sessions_planned, sessions_done, meals_planned, meals_done}` + today → statuses, streak, weeks. 
- `ComplianceQuery` — loads plans/sessions/meals/completions (no N+1), builds facts, calls the PORO. `ProgressQuery#call` merges it.
- Mobile: streak block + Mon–Sun dots in Hoy (`plan.tsx`), compliance blocks (weekly % bars, workouts done) in Progress; hidden / empty copy when `has_data` is false. i18n es.
- Docs: `motor-reglas.md` (new section, provisional + checklist item), `contrato-api.md`, tests.

## Out of scope
Gamification, streak notifications, per-week best streak.
