# Review: NUTRI-111

## Pre-review checks
- `novaspec/guardrails/review-checks.sh NUTRI-111 master` → exit 0. Diff non-empty ✓. The "Files to touch" check was **skipped**: the script's `awk` (3-arg `match`, GNU-only) fails on macOS BSD awk, so it reported "no section". Root has no `package.json`, so lint/test were skipped by the script.
- Run manually in `mobile/`: `tsc --noEmit` ✓ (exit 0), `expo lint` ✓ (exit 0), `jest --ci` ✓ (88 suites, 796 tests passed).

## Spec compliance
- [✓] Sin stack / `backBehavior="history"`: secondary screens stay hidden tab routes; details (`training/[id]`, `nutrition/[id]`, `exercise/[id]`, `recipe/[id]`) declared with `href: null` in `mobile/src/app/(app)/_layout.tsx:42-48`. No route/URL moves; `/join/<code>` covered by `join-deep-link.test.tsx`.
- [✓] Pestaña padre: `PARENT_TAB` in `mobile/src/components/ui/tab-bar.tsx:35-50` matches the closed map exactly. Pressing the marked parent from a hidden child navigates (uses `onIt`, not `focused`) — `tab-bar.tsx:79,91`.
- [✓] `ScreenHeader`: safe-area via `SafeAreaInsetsContext` (0 without provider), own `Spacing.three` side margin, `showBack` default `true` (`screen-header.tsx:25-44`). Root tabs use `showBack={false}`: Check-in (`checkin.tsx:178,208,425`), Progreso (`progress.tsx:144`), Perfil (`profile.tsx:91`). Hoy keeps its greeting with top inset instead of `paddingTop: 60` (`plan.tsx:233-236`).
- [✓] Header outside the scroll and in loading/error: injuries, goal, meal-times, coach, notices, notification-preferences, edit-profile, progress, check-in. Unchanged screens (nutrition, exercise, recipe, legal, messages) already had it at the root, outside the `ScrollView`.
- [✓] Perfil groups «Mi plan» / «Mi entrenador» (Mensajes only with coach) / «Avisos y privacidad» / «Cuenta»; no API calls, no counters (`profile.tsx:46-86`).
- [✓] A59 «Escribir a tu entrenador» → Mensajes (`coach-card.tsx:57`, `coach-screen.tsx:120-126`).
- [✓] Avisos: preferences as icon button in header `right` slot with a11y label; «N sin leer» + «Marcar todo como leído» in one row (`notices.tsx:57-95`). Fallbacks of Preferencias and Privacidad → Perfil (`notification-preferences.tsx`, `privacy.tsx:71`).
- [✓] `coach_comment` → `/(app)/checkin` (`features/notices/notices.ts:117-118`).
- [✓] Hoy: «Ver comidas ›» on Calorías (`plan.tsx:413-417`), photo opens session, «Tu día» rows pressable (session → detail, meal → its day via `day` param, honoured by `nutrition/[id].tsx:71-73`). Two sessions: no repeated «Entreno de hoy» chip (`plan.tsx:329`).
- [✓] B54: rest day shows next session + «Ver próximo entreno» (`plan.tsx:370-384`); session selector in training detail (`training/[id].tsx:149-202`), replaces in place via `router.setParams`.
- [✓] B18 title «Entreno de hoy» / «Entreno del <día> <n>» (`hoy.ts:303-313`); B42 «Comidas de la semana».
- [✓] B21: done/skipped status, feedback and undo moved into the flow near the top; footer only for pending actions (`training/[id].tsx:518-579, 654`).
- [✓] C6 «Volver a Hoy» on result (`checkin.tsx:471-472`); C8 review card after question 1 and its buttons (`checkin.tsx:384-388`).
- [✓] A15 back on Acceso with `/welcome` fallback (`login.tsx:79`, `auth-shell.tsx:44-62`); A20 «Volver a iniciar sesión» always visible, also in no-token state (`reset-password.tsx:31,127`).
- [✓] Tests, screenshots (`tools/screenshots/screens.json`) and client manual updated.

## Conventions
- All new visible text goes through `t()` with keys in `i18n/es.ts`; comments in English. No hardcoded strings found in the diff (only the pre-existing brand «Nutriforma»/«N» in `auth-shell.tsx`).
- Hooks order OK: `useContext` in Hoy and `useRouter` in TrainingDetail/Result/CoachScreen are called unconditionally before early returns; `SessionSelector`'s `useEffect` runs before its `return null`.
- Null safety: Hoy no longer uses `training!` / `nutrition!` (ids read with `?.` in `openSession`/`openMeals`, `plan.tsx:217-230`); `nextSession` only runs when `trainingDay !== null`.
- `tasks.md` still shows tasks 2–10 unchecked although all are implemented and committed (bookkeeping only).

## Decisions
- No conflicts. `app-back-via-tab-history` respected (no stack, `useGoBack(fallback)` everywhere). `navigation-gate-fail-open` untouched.

## Risks
- `ScreenHeader` now carries its own top inset and side padding: any future caller that wraps it in a padded container gets double margin. All current callers checked; none do.
- Onboarding wizard and disclaimer gate replaced the fixed `Spacing.six` top padding with `insets.top + Spacing.two`: on web (inset 0) the top block sits ~16 px higher than before. Visible in the regenerated screenshots; consistent with T8 but a small visual change.
- Hoy's loading spinner (`plan.tsx:193-199`) is centred, so no inset is needed. Not an issue.
- Guardrail script's "Files to touch" check never runs on macOS (BSD awk). This is a framework problem, not a ticket problem.

## Blockers
- None.

## Suggestions
- Tick tasks 2–10 in `context/changes/active/NUTRI-111/tasks.md` before wrap.
- Avisos/Mensajes opened from Perfil mark Hoy as parent (the closed decision says so). If users find it confusing, revisit it in a follow-up, not here.
- Consider making `review-checks.sh` portable (no GNU-only `match(..., arr)`), so the declared-files check actually runs.

## Verdict
✓ Ready for /nova-wrap
