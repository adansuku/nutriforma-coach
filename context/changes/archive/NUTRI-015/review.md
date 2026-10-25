# Review: NUTRI-015

## Pre-review checks

- `bash novaspec/guardrails/review-checks.sh NUTRI-015 master` still exits 0
  without checking anything: BSD `awk` breaks the declared-files test and the
  lint/test scripts live in `mobile/`, not the repo root. See
  `context/gotchas/review-checks-false-pass-macos.md`. Verified by hand instead.
- Diff non-empty; all declared files from `tasks.md:8-21` are present, plus the
  detail screens, `i18n/es.ts` and `hoy.test.ts` that `tasks.md` still omits
  (planning-doc drift, no code impact). `backend/` is untouched.
- `cd mobile && npm test` → **28 suites / 139 tests** green; the plan +
  nutrition suites are **3 suites / 12 tests**.
  `npm run typecheck` and `npm run lint` clean.

## Fix verification

1. **Sheet state** — ✅ closed. Both screens key the sheet by the active id
   (`training/[id].tsx:157`, `nutrition/[id].tsx:154`), so the success path
   (`training/[id].tsx:72-73`, `nutrition/[id].tsx:74-75`) unmounts it and the
   next open starts clean; Cancelar/backdrop still reset through `close()`
   (`substitution-sheet.tsx:46-49`). The two-open test reopens the first
   exercise, presses Confirmar without choosing and asserts the API is still
   called once (`training-detail.test.tsx:83-87`).
2. **Honest labels and duration** — ✅ closed. `intensityLabel(null)` and
   `equipmentLabel(null)` return «—» (`labels.ts:7`, `:15`); the average only
   uses non-null RPEs (`training/[id].tsx:38-39`); the duration card uses
   `!= null`, so null **and** undefined render «—» (`:109-111`), and the
   summary line is not rendered at all when the duration is unknown
   (`:99-103`). The run test now uses `duration_minutes: null` and asserts no
   «0 min» and at least three «—» for duration/intensity/material
   (`training-detail.test.tsx:90-103`).
3. **Copy** — ✅ closed. Grams are the `nutrition.grams` key («gramos»,
   `es.ts:48`) at the bars (`nutrition/[id].tsx:117-118`), the meal line uses
   `nutrition.proteinAmount` (`:134-135`, key at `es.ts:49`) instead of
   lowercasing translated text, and the unused `nutrition.recipe` key is gone.
4. **Meal reason test** — ✅ closed. The test taps «No me gusta» and asserts
   `reason: 'disliked'` (`nutrition-detail.test.tsx:94`, `:97`).
5. **Hoy refetch** — ✅ closed in behaviour. Hoy uses
   `useFocusEffect(useCallback(() => { load(); }, [load]))`
   (`plan.tsx:3`, `:65`) with a stable `load` (`:50-60`), so returning from a
   detail refetches plans and check-ins. The test mock maps `useFocusEffect` to
   `useEffect` (`plan-screen.test.tsx:11`); it proves the mount load, not the
   refocus (see Suggestions).
6. **`rest_seconds`** — ✅ `PlannedExercise.rest_seconds` typed
   (`plans.ts:16`) and rendered as «4 × 8 · descanso 90 s»
   (`training/[id].tsx:131-139`, `es.ts:40`, test
   `training-detail.test.tsx:66`), matching `canvas.md:60`.

## Spec compliance

- [✓] Entreno detail: header photo, three metric cards, numbered list,
  series × reps + rest, tip and per-exercise Cambiar
  (`training/[id].tsx:94-152`); «Empezar» omitted per closed decision.
- [✓] Comida detail: ring, three ProgressBars in «gramos», meal cards with
  photo, kcal, protein and translated tags, per-meal Cambiar
  (`nutrition/[id].tsx:96-150`); «Ver receta» omitted per closed decision.
- [✓] Reusable sheet, ≤ 3 taps + confirm, reason recorded in both payloads
  (`training/[id].tsx:67-71`, `nutrition/[id].tsx:69-72`), values matching
  `Substitution::REASONS` (`substitutions.ts:6`,
  `backend/app/models/substitution.rb:13`).
- [✓] Types match the serializers: nested `equipment`/`type`, recipe macros,
  recipe `image_url`, `rest_seconds` (`plans.ts:5-18`, `:50-56`,
  `recipes.ts:12`).
- [✓] Params: Hoy passes plan id + session id (`plan.tsx:132-137`); an old
  `/training/<sessionId>` link resolves to «No encontramos este entreno»
  (`training/[id].tsx:36`, `:88-91`), as accepted in `proposal.md:34-36`.
- [✓] Nine known tags translated, unknown codes passed through
  (`labels.ts:22-38`), matching the seeded vocabulary.
- [✓] Run/empty sessions invent nothing: «Sesión continua…», «—» for unknown
  duration/intensity/material (`training/[id].tsx:109-114`, `:150-151`;
  `labels.ts:7`, `:15`), covered by `training-detail.test.tsx:90-103`.
- [✓] Unknown duration is consistent: summary omitted (`:99-103`) and card
  «—» (`:109-111`), including `undefined`.
- [✓] «Sin abreviaturas; textos vía `t()`»: «gramos» and «gramos de proteína»
  are keys, no `.toLowerCase()` on translated copy and no literal «g».
- [✓] Tests cover the reason flow on both screens, the two-open reset, the run
  session and the null duration; jest, typecheck and lint are green.
- [✓] No new endpoint and no backend diff (`plans.ts:65`, `:79`).
- [✓] The tap count still holds: open sheet → choose alternative → optional
  chip → confirm (≤ 3 taps + confirm).

## Conventions

- Screens follow the house style: small components, `StyleSheet.create` at the
  bottom, theme tokens, `t()` for copy, `useColors()`.
- The two `// eslint-disable-next-line react-hooks/set-state-in-effect` lines
  (`training/[id].tsx:33`, `nutrition/[id].tsx:38`) still lack the rationale
  `plan.tsx` previously carried. The rule cannot see past the async boundary,
  but `lint-debt-fix-dont-silence.md:11-14` rejected point disables as the
  default; add the reason or extract the fetch hook.
- `substitution-sheet.tsx:124` keeps the hardcoded scrim
  `rgba(12, 26, 18, 0.35)` although `theme.ts:5-7` forbids hardcoded colours
  and `Colors.light.overlay` exists.
- `import { Alternative, SubstitutionSheet }` (`training/[id].tsx:12`,
  `nutrition/[id].tsx:16`) imports a type as a value; neighbouring modules use
  `import type`.
- «Cambiar» remains a bare `Pressable` around 15 px text
  (`training/[id].tsx:143-145`, `nutrition/[id].tsx:137-139`), below the 48 px
  `TouchTarget` and the story's «toques grandes».
- Test placement is split (`features/plan/training-detail.test.tsx` vs the new
  `features/nutrition/`); `plan-screen.test.tsx:49-77` fixtures still omit the
  new recipe macros (untyped mocks hide it).
- Untracked `.agents/` and `novaspec/skills/nova-spec/` remain unrelated
  framework artifacts; keep them out of the PR.
- `hoy.kcal` was fully replaced by `common.kcal`; no stale references.

## Decisions

- `plan-day-computed-in-mobile` respected: nutrition derives the day from the
  plan's own `starts_on` with the shared helper (`nutrition/[id].tsx:41`);
  training keeps the `sessionId` passed by Hoy, per `proposal.md:34-36`.
- `lint-debt-fix-dont-silence` is not contradicted in behaviour, but the two
  new uncommented disables are close to the alternative it discarded; see
  Conventions.
- `light-only-theme-mvp1` unaffected; the scrim is a token issue, not a
  theme-mode issue.
- `api-base-hosturi-over-platform`, `navigation-gate-fail-open`,
  `clinical-logic-single-source-of-truth`, `injury-area-closed-selector` and
  `pundit-*` are untouched. No new decision is needed (`proposal.md:62`).

## Risks

- **Alternatives still ignore the athlete's constraints.** Exercises are
  filtered only by `muscle_group` (`training/[id].tsx:47-49`), so a home
  athlete (or one who just chose «No tengo material») can be offered gym
  exercises; meals list every recipe (`nutrition/[id].tsx:51`) and the backend
  accepts any id (`backend/app/services/apply_substitution.rb:20-25`), so a
  vegan user can swap into a meat recipe. Out of the written AC, but worth a
  follow-up filter by equipment/diet.
- **Errors are flattened into "not found".** Both details `.catch(() => null)`
  (`training/[id].tsx:29-30`, `nutrition/[id].tsx:34-35`) show «No
  encontramos…» for offline/401/500. `ApiError.status` can distinguish 404.
- **Focus refetch can wipe Hoy on a transient error.** `load` sets
  training/nutrition to `null` on any failure (`plan.tsx:50-60`), so returning
  from a detail while offline now replaces the plan with «Aún no tienes plan»
  and its «Generar mi plan» CTA. Preserve the previous state on error.
- **A reload failure is reported as a write failure.** `await load()` sits
  inside the write `try` (`training/[id].tsx:66-75`,
  `nutrition/[id].tsx:68-77`): if the write succeeds but the refetch fails, the
  sheet says the change was not saved and a retry would substitute again.
- **Stale-response race in `openChange`.** A slow response for exercise A can
  overwrite B's alternatives after a quick reopen
  (`training/[id].tsx:42-59`; nutrition `:46-61`).
- **Modal accessibility.** The backdrop is a label-only `Pressable`
  (`substitution-sheet.tsx:54`) with no role and a duplicate «Cancelar»
  label; the sheet has no `accessibilityViewIsModal`; the selected PhotoCard
  exposes no `accessibilityState.selected`
  (`substitution-sheet.tsx:66-81`), so selection is colour-only. Errors are not
  announced.
- **Sheet height/safe area.** No max height or vertical scroll, and the bottom
  padding is fixed (`substitution-sheet.tsx:126-136`) rather than using
  `useSafeAreaInsets`; check on a small phone.
- **Hoy's calorie Card hides its value from screen readers.**
  `Card` sets `accessibilityLabel={title}` (`card.tsx:28`), so the pressable
  card announces only «Calorías», not «1 750 / 2 340»
  (`plan.tsx:148-165`).
- **Tests do not pin every claim.** The getter arguments are not asserted
  (`training-detail.test.tsx:16`, `nutrition-detail.test.tsx:16`); the Hoy
  mock proves mount, not refocus; the macro regex
  (`nutrition-detail.test.tsx:84`) does not assert «gramos»; the nutrition
  test uses the real clock (`:20-24`).
- **Empty strength sessions get run copy** («Sesión continua…») if the builder
  finds no suitable exercise (`training/[id].tsx:150-151`).

## Blockers

None. The five previous blockers are closed in behaviour and, except for the
focus-refetch nuance noted above, in tests: sheet state (`key` + two-open
regression), honest unknown values (labels, RPE average, summary/card duration
+ run test), copy («gramos»/«gramos de proteína», dead key removed), meal
reason assertion and Hoy refetch on focus. The `rest_seconds` suggestion is
also implemented.

## Suggestions

- Assert the focus refetch in Hoy (trigger the mocked `useFocusEffect`
  callback a second time) and assert the exact «gramos» copy and the getter
  arguments.
- Keep the run test independent of the clock and add a null-duration case to
  the nutrition suite if the API ever returns partial plans.
- Filter alternatives by the profile's equipment and the plan's dietary tags
  (or record it as a follow-up ticket before shipping).
- Distinguish `ApiError.status === 404` from transport errors and preserve the
  previous Hoy state when a refetch fails.
- Separate the refetch from the write `try`, and add a request token to
  `openChange` so a stale list cannot overwrite the active item.
- Use `Colors.light.overlay` for the scrim, `useSafeAreaInsets` for the sheet,
  `accessibilityViewIsModal` on the sheet, a role or `accessible={false}` on
  the backdrop, and `accessibilityState.selected` on the chosen card.
- Widen the «Cambiar» tap target; consider a check icon for the selected
  alternative instead of colour alone.
- Use `import type` for `Alternative`, and either justify or remove the two
  point disables in the detail screens.
- Update `context/services/mobile.md` at wrap: it still calls `training/[id]`
  a placeholder and does not list the nutrition detail, the new getters or
  `rest_seconds`.

## Verdict

✓ Ready for /nova-wrap
