# mobile

## Purpose
Expo / React Native app (TypeScript) — the athlete-facing client: sign-in,
plan viewing, weekly check-in and progress. Exports to web if needed.

## Routes (expo-router, file-based, typed routes on)
- `src/app/_layout.tsx` — root: loads Barlow fonts, then wraps in `AuthProvider`
- `src/app/login.tsx` — public
- `src/app/index.tsx` — entry gate → login / onboarding / app (see gate decision)
- `src/app/onboarding.tsx` — new-user profile wizard; auto-generates plans then → plan
- `src/app/(app)/` — authed group: `plan` (tab label "Hoy", view + per-row
  substitution), `checkin`, `progress`, `profile`, `edit-profile` and
  `injuries` (both hidden, `href: null`). `_layout.tsx` gates on session +
  profile and uses the custom `TabBar`.

## Public exports — `src/api/`
- `client.ts` — `request<T>(path, { method, body, auth })`, re-exports `API_BASE`,
  `class ApiError extends Error { status }`. Prefixes `/v1`, sets JSON headers,
  attaches the bearer token, captures refreshed tokens from the `Authorization`
  response header, maps `{ error }` bodies to `ApiError`.
- `base-url.ts` — `resolveApiBase({ env, platform, hostUri, isDev })` (pure) +
  `API_BASE` (see decision).
- `auth.ts` — `register(email, password, name)`, `login(email, password)`,
  `me()`, `logout()` → `User`
- `profile.ts` — `getProfile()` (404→null), `createProfile(input)`,
  `updateProfile(input)` → `Profile`
- `plans.ts` — `latestTrainingPlan()`, `generateTrainingPlan()`,
  `latestNutritionPlan()`, `generateNutritionPlan()`
- `exercises.ts` / `recipes.ts` — `listExercises({ muscle_group? })`,
  `listRecipes()` (read-only catalogue, for substitution alternatives)
- `substitutions.ts` — `substituteExercise(id, { exercise_id, reason? })`,
  `substituteMeal(id, { recipe_id, reason? })` → `{ substitution_id }`. Flat body.
  `SubstitutionReason` mirrors backend `Substitution::REASONS`.
- `checkins.ts` — `prepareCheckin()`, `createCheckin(input)` → `{ checkin,
  adjustment }`, `listCheckins()`, `listAdjustments()`. `adjustment` is `null`
  when no rule fired; `delta_kcal` is a percent, `delta_volume` a fraction (×100).
- `injuries.ts` — `listInjuries()`, `createInjury(input)`, `deleteInjury(id)`
- `measurements.ts` — `listMeasurements()`, `createMeasurement(input)` (body
  wrapped as `{ measurement: input }`), `getProgress({ from?, to? })` →
  `ProgressSeries` (`weight`, `adherence`, `performance`, `energy`)
- `storage.ts` — `saveToken`, `getToken`, `clearToken` (SecureStore native,
  localStorage web, key `nutriforma.jwt`)

## Key schemas
- `User = { id, email, name: string | null, subscription: 'free'|'pro'|'elite', created_at? }`
- `TrainingPlan = { id, starts_on, week, status, sessions: TrainingSession[] }`
- `TrainingSession = { id, day, type, duration_minutes, exercises: PlannedExercise[] }`
- `PlannedExercise = { session_exercise_id, exercise: { id, name, muscle_group }, sets, reps, rpe }`
- `NutritionPlan = { id, week, target_kcal, protein, carbs, fat, meals[] }`
- `Checkin` — mirrors `CheckinSerializer::FIELDS`: id, week, date, weight, energy,
  hunger, sleep, adherence, workouts_done, digest_bloating, digest_transit, rpe,
  performance, discomfort.

## Public exports — i18n
- `src/i18n/` — `t(key, params)`, typed flat dictionary `es` (MVP 1 only),
  missing key returns the key. Keys namespaced by screen (`hoy.*`), plus
  `meal.*`, `session.*`, `date.*`. No dependency; see `docs/04-stack/i18n.md`.

## Public exports — other
- `src/auth/context.tsx` — `AuthProvider`, `useAuth()` (`user`, `hasProfile`
  `true|false|null`, `loading`, `signIn`, `signUp`, `signOut`, `refreshProfile`)
- `src/components/ui/` — `Button` (primary/secondary/tertiary, 56 px),
  `Card`, `PhotoCard` (photo + veil + title, brand monogram when the photo is
  missing or fails to load), `Chip`, `ProgressRing`, `ProgressBar`, `StepBar`,
  `ScaleOption`, `ScreenHeader`, `TabBar`, `Field`, `OptionGroup`, `TabIcon`
- `src/constants/theme.ts` — `Colors` (light + dormant dark map), `Brand`,
  `Type` (body 17 / secondary 15 / label 14), `Radius`, `Spacing`,
  `TouchTarget` 48, `ButtonHeight` 56. Light only in MVP 1 — see decision.
- `src/constants/profile-options.ts` — `Option[]` enums incl. `INJURY_AREAS`
  (10 zones, must match `Rules::InjuryZoneMap::ZONES` 1:1)
- `src/features/hoy/` — `hoy.ts`: `planDayIndex` (day 1–7 from `starts_on`),
  `sessionForToday`, `mealsForToday`, `plannedKcal`, `needsCheckin` (7 days),
  `longDate`, `formatNumber`, meal/session labels. `(app)/plan.tsx` is the Hoy
  panel and refetches on focus.
- `src/features/checkin/` — `scale-labels.ts` (provisional 1-5 labels, pending
  expert validation), `format.ts`, `clinical.ts` (`needsClinicalDisclaimer`)
- `src/features/progress/line-chart.tsx` — pure `LineChart` over `react-native-svg`
- `src/features/plan/substitution-reasons.ts` — `EXERCISE_REASONS`, `MEAL_REASONS`
- `src/features/plan/substitution-sheet.tsx` — bottom sheet: alternatives as
  PhotoCards, optional reason chips, Confirmar/Cancelar. Remount per item
  (`key`) so state never leaks between openings.
- `(app)/training/[id].tsx` — workout detail (header photo, duration/intensity/
  material, numbered exercises with rest, change per exercise).
- `(app)/nutrition/[id].tsx` — meal day (ring, macro bars planned/target, meal
  cards with tags, change per meal).

## Dependencies
- Backend `/v1` API; base URL auto-resolved per env by `base-url.ts`
  (`EXPO_PUBLIC_API_BASE` wins; web/iOS-sim=localhost; android-emu=`10.0.2.2`;
  physical device=LAN IP; port 5002).
- expo-secure-store, expo-router, react-native-reanimated, expo-font +
  `@expo-google-fonts/barlow`(-condensed), react-native-svg, expo-glass-effect

## Testing
- `jest-expo` + `@testing-library/react-native`. `npm test`, `npm run test:ci`,
  `npm run typecheck`, `npm run lint`. CI runs them on `mobile/**`.
- Native deps mocked with `jest.mock`; reanimated needs the manual mock (gotcha).
- Covered: every `api/*` module, `auth/context`, `line-chart`, the screen suites
  (`plan`, `progress`, `injuries`, `checkin`) and every `components/ui` primitive.

## Notes
- Entry gate fails open on unknown profile state — `navigation-gate-fail-open`.
- API base URL — `api-base-hosturi-over-platform`.
- Light-only palette in MVP 1 — `light-only-theme-mvp1`.
- Clinical conditions live in pure, tested helpers — `clinical-logic-single-source-of-truth`.
- A custom `tabBar` receives routes hidden with `href: null` — see gotcha
  `expo-router-custom-tabbar-hidden-routes`.
- La sustitución vive en los detalles (hoja inferior); los detalles cargan el
  plan por id (`getTrainingPlan`/`getNutritionPlan`) y buscan la sesión/comida,
  sin endpoint nuevo.
- El día del plan se calcula en mobile hasta NUTRI-023 —
  `plan-day-computed-in-mobile`.
- Injury zone is a closed selector — `injury-area-closed-selector`.

## Last update: 2026-10-25 — NUTRI-015 (workout/meal detail + change sheet)
