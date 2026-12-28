# Review: NUTRI-014

## Pre-review checks

`bash novaspec/guardrails/review-checks.sh NUTRI-014 master` still exits **0**
while failing on macOS (BSD awk has no 3-arg `match()`), so the declared-files,
lint and test checks were skipped again:

```
✓ Diff is non-empty.
awk: syntax error at source line 5
 context is
	      if (match($0, >>>  /[`"]?([\.a-zA-Z0-9_\/-]+\.[a-zA-Z0-9]+)[`"]?/, <<< 
awk: illegal statement at source line 5
awk: illegal statement at source line 5
ℹ︎ tasks.md has no 'Files to touch' section — skipping declared-files check.
ℹ︎ No lint script — skipping.
ℹ︎ No test script — skipping.
```

Checked by hand instead (the script skips `mobile/` + `backend/` and cannot see
untracked files):

- Every `## Files to touch` from `tasks.md:8-17` exists in the working tree, plus
  the new `mobile/src/i18n/`, `mobile/src/features/hoy/`,
  `mobile/src/app/(app)/training/` and the `recipes_spec.rb` edit.
- `npx jest src/features/hoy src/features/plan/plan-screen.test.tsx src/i18n`
  → 3 suites / 29 tests green; `npx tsc --noEmit` clean.
- Orchestrator-verified: mobile 26 suites / 134 tests, `typecheck`, `lint`;
  backend full suite 268 + 5 examples in `spec/requests/v1/recipes_spec.rb`,
  rubocop clean. (Local `bundle exec rspec` is not runnable here: gems not
  installed in this environment.)

## Round-1 blockers re-check

1. **✓ Session vocabulary closed.** `SESSION_KEYS` now maps `strength`, `run`
   and `run_quality` (`mobile/src/features/hoy/hoy.ts:38-43`), matching the only
   types the generator emits (`backend/app/domain/rules/training_plan_builder.rb:44-50`).
   The strings exist (`mobile/src/i18n/es.ts:41-45`, `session.cardio` removed),
   the unit test asserts `run` → «Carrera» and `run_quality` → «Carrera de
   calidad» (`mobile/src/features/hoy/hoy.test.ts:147-153`), and the screen test
   now uses a real `run` session and asserts the chip
   (`mobile/src/features/plan/plan-screen.test.tsx:39,94`).
2. **✓ Run meta closed.** `workoutMeta(…, 0)` returns `'{minutes} min'`
   (`hoy.ts:120-125`, `es.ts:14`), covered at `hoy.test.ts:159` and asserted as
   «45 min» in the screen test (`plan-screen.test.tsx:95`). The canvas line for
   strength sessions is unchanged (`hoy.test.ts:157-158`).
3. **✓ Nutrition day closed.** `NutritionPlan` declares `starts_on`
   (`mobile/src/api/plans.ts:27-41`), which the detail endpoint already returns
   (`backend/app/serializers/nutrition_plan_serializer.rb:5-17`,
   `docs/03-api/contrato-api.md:186,192`), and the screen derives the meal day
   from it (`mobile/src/app/(app)/plan.tsx:94`). A nutrition-only plan (training
   `null`) now lands on its own day instead of day 1; the fixture carries
   `starts_on` (`plan-screen.test.tsx:48`).

## Spec compliance

- [✓] **Día real matches the backend.** `planDayIndex` (`hoy.ts:52-60`) is
  `((today - starts_on) mod 7) + 1` with a day-1 clamp, matching
  `starts_on: Date.current` (`backend/app/services/generate_training_plan.rb:42`)
  and `day: index + 1` (`training_plan_builder.rb:30-35`). Start, week wrap and
  future `starts_on` are tested (`hoy.test.ts:71-87`) and DST-safe because the
  helper normalises through `Date.UTC` of local date parts.
- [✓] **The session shown is the real day, not `sessions[0]`.** Both the unit
  test (`hoy.test.ts:91-92`) and the screen test (starts_on six days back → day
  7 while the first session is day 1, `plan-screen.test.tsx:20-51,89-104`) fail
  a `sessions[0]` implementation.
- [✓] **Rest, empty and failure states.** Rest card with no CTA
  (`plan.tsx:137-141`, test `plan-screen.test.tsx:132-139`); empty state
  generates both plans (`plan.tsx:67-82,106-118`, test `:141-155`); the
  generate-failure branch now shows `hoy.generateError` (`plan.tsx:77-78`) and
  is covered (`plan-screen.test.tsx:117-130`).
- [✓] **Check-in window.** No check-in or `>= 7` days (`hoy.ts:94-101`),
  unit and screen tested (`hoy.test.ts:127-139`, `plan-screen.test.tsx:157-173`),
  matching `proposal.md:41-43`.
- [✓] **i18n complete.** Every visible string in the touched screens goes
  through `t()` (`plan.tsx:102-206`; `mobile/src/app/(app)/training/[id].tsx:15,17`);
  no hardcoded Spanish literal remains, and all keys referenced by code exist in
  `es.ts:4-66` (including `hoy.workoutDuration`, `session.run`,
  `session.run_quality`). The dictionary test still checks non-empty/unique keys
  and now allows `_` in key segments (`mobile/src/i18n/index.test.ts:9`).
- [✓] **Serializer + docs + spec.** `image_url` in
  `RecipeSerializer::LIST_FIELDS` (`backend/app/serializers/recipe_serializer.rb:6`),
  documented (`docs/03-api/contrato-api.md:133`), additive for `/recipes`, its
  detail view and the nested meal recipe, and now asserted by
  `backend/spec/requests/v1/recipes_spec.rb:22-35`.
- [✓] **Buttons ≥ 56 px.** All CTAs use `Button` + `fullWidth`
  (`plan.tsx:110-115,131-135,198-203`; `ButtonHeight = 56`,
  `mobile/src/constants/theme.ts:118`).
- [✓] **Canvas deviations are now recorded.** No meal hours / no streak are
  closed decisions (`proposal.md:44-46`); the ring and cards stay informative
  until 015 (`proposal.md:54`); the 200×180 carousel card and the removed
  «Ver todas» tile are recorded with the reason (`proposal.md:59-61`). The
  16:9 workout card (`docs/08-diseno/canvas.md:36`) is still approximated with
  `height={180}` (`plan.tsx:126`), which is a cosmetic leftover already covered
  by the recorded size deviation.
- [✓] **kcal formatting.** The meal card now uses
  `formatNumber(meal.recipe.kcal)` (`plan.tsx:187`), so thousands keep the space
  required by `docs/04-stack/i18n.md:46`.

## Conventions

- `mobility` is still present twice: as a defensive alias
  (`hoy.ts:42`, `es.ts:44`) and as the day-7 fixture in the helper test
  (`hoy.test.ts:31`). The backend never emits a `mobility` session (it is an
  *exercise* type), but nothing is masked any more: the label test uses the real
  `run`/`run_quality` vocabulary and `sessionForToday` is type-agnostic. Harmless;
  switching the fixture to `run` would remove the last misleading value.
- `mobile/src/features/plan/substitution-reasons.ts` still has zero importers
  (the substitution UI moved to 015). Keeping it for 015 is fine, but it is
  currently dead code and `tasks.md` does not say so.
- `session.duration_minutes ?? 0` (`plan.tsx:128`) still renders «0 min» when the
  field is null; omitting the line would be cleaner.
- The `// eslint-disable-next-line react-hooks/set-state-in-effect` at
  `plan.tsx:62-65` predates this diff (unchanged) and is the pattern
  `lint-debt-fix-dont-silence` asks to fix, not silence. Not a regression of this
  ticket.
- No leftover imports, prints or styles from the removed substitution UI; the
  removed «Ver todas» tile left no unused style (`plan.tsx:212-230`).
- `plan-screen.test.tsx` tests the Hoy screen/helpers while living under
  `features/plan/`; it is the path declared in `tasks.md:12`, so acceptable.
- Untracked `.agents/` (symlink to `novaspec/skills`) and
  `novaspec/skills/nova-spec/SKILL.md` are framework files, not NUTRI-014, and
  should stay out of the wrap commit.

## Decisions

- [✓] `light-only-theme-mvp1`: only `useColors()` tokens; `c.danger` exists in
  both maps (`mobile/src/constants/theme.ts:32,50`); no dark branch.
- [✓] `catalog-images-stock-urls`: `image_url` consumed as a URL with the
  `PhotoCard` monogram fallback on missing/failed images
  (`mobile/src/components/ui/photo-card.tsx:22,46-60`).
- [✓] `clinical-logic-single-source-of-truth` and `navigation-gate-fail-open`
  are untouched.
- [✓] No live-decision conflicts. The remaining `eslint-disable` is pre-existing
  and unchanged.

## Risks

- **Check-in card goes stale.** Tabs stay mounted and data loads only on mount
  (`plan.tsx:50-65,196`); after completing the check-in from the CTA the card
  still shows until remount. A focus refetch would close it without touching 024.
- **Timezone boundary.** `planDayIndex` uses the device local date
  (`hoy.ts:53-56`) while `starts_on` is anchored with `Date.current` on the
  server; users far from the server TZ can cross a day boundary. Assigned to 023
  in `proposal.md:87-88`.
- **`(app)/training/[id]` lives inside the Tabs navigator.** It is not hidden in
  `mobile/src/app/(app)/_layout.tsx:17-25`, so the detail renders with the tab
  bar; back works via `ScreenHeader` → `router.back()`
  (`mobile/src/components/ui/screen-header.tsx:21`). NUTRI-015 should decide
  whether it becomes a Stack/hidden route.
- **No nutrition-only regression test.** Blocker 3 is fixed by inspection
  (`plan.tsx:94`) but nothing renders the training-`null` case; a cheap test
  would pin it.
- **DST-flaky check-in test.** `new Date(today.getTime() - 7 * 86_400_000)`
  (`plan-screen.test.tsx:158`) can land six days back across a DST change; the
  file's `setDate` helper (`:23-24`) avoids it.
- **Nested serializer path not spec'd.** The new spec covers `/v1/recipes`
  (`recipes_spec.rb:22-35`) but not the nested `recipe.image_url` of a generated
  nutrition plan; the field is additive, so risk is low.
- **kcal semantics are correct.** Meals are created with `servings: 1.0`
  (`generate_nutrition_plan.rb:44`), substitution only swaps the recipe
  (`apply_substitution.rb:35-38`), and `Recipe#kcal` is the recipe-level value
  (`base_servings` 1), so the card shows the per-portion value.
- **Removing substitution** is the acknowledged temporary regression
  (`proposal.md:50-52`); `src/api/substitutions.ts` is unused until 015.

## Blockers

- None.

## Suggestions

- Switch the `mobility` fixture at `hoy.test.ts:31` to `run` and decide whether
  the `session.mobility` alias should stay (the canvas still names Movilidad).
- Add a screen test for a nutrition-only plan (training `null`, nutrition
  `starts_on` a few days back) to lock the day-index fix.
- Refetch on focus so the check-in card disappears after the CTA flow.
- Make the check-in test date arithmetic DST-safe (use `setDate`, not
  `86_400_000`).
- Include unit + «Planificado» in the ring's `accessibilityLabel`
  (`plan.tsx:146-153`); the visible qualifier is a separate text node.
- Omit the meta line when `duration_minutes` is null instead of «0 min».
- Add the nested `recipe.image_url` assertion to the nutrition-plan request spec.
- Filter `.agents/` and `novaspec/skills/nova-spec/` out of the wrap commit.

## Verdict

✓ Ready for /nova-wrap
