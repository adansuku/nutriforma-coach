# mobile

## Purpose
Expo / React Native app (TypeScript) — the athlete-facing client: sign-in,
plan viewing, weekly check-in and progress. Exports to web if needed.

## Routes (expo-router, file-based, typed routes on)
- `src/app/_layout.tsx` — root: wraps everything in `AuthProvider`
- `src/app/login.tsx` — public
- `src/app/index.tsx` — entry gate → login / onboarding / app (see gate decision)
- `src/app/onboarding.tsx` — new-user profile wizard; auto-generates plans then → plan
- `src/app/(app)/` — authed group: `plan` (view + per-row exercise/meal
  substitution), `checkin`, `progress`, `profile`, `edit-profile` and `injuries`
  (both hidden, `href: null`). `_layout.tsx` gates on session + profile.

## Public exports — `src/api/`
- `client.ts` — `request<T>(path, { method, body, auth })`, re-exports `API_BASE`,
  `class ApiError extends Error { status }`. Prefixes `/v1`, sets JSON headers,
  attaches the bearer token, captures refreshed tokens from the `Authorization`
  response header, maps `{ error }` bodies to `ApiError`.
- `base-url.ts` — `resolveApiBase({ env, platform, hostUri, isDev })` (pure) +
  `API_BASE`. Resolves the backend URL per environment (see decision).
- `auth.ts` — `register(email, password, name)`, `login(email, password)`,
  `me()`, `logout()` → `User`
- `profile.ts` — `getProfile()` (404→null), `createProfile(input)`,
  `updateProfile(input)` → `Profile` · types `Profile`, `ProfileInput`
- `plans.ts` — `latestTrainingPlan()`, `generateTrainingPlan()`,
  `latestNutritionPlan()`, `generateNutritionPlan()`
- `exercises.ts` — `listExercises({ muscle_group? })` → `Exercise[]` (read-only
  catalogue, for substitution alternatives). `recipes.ts` — `listRecipes()` →
  `Recipe[]`.
- `substitutions.ts` — `substituteExercise(id, { exercise_id, reason? })`,
  `substituteMeal(id, { recipe_id, reason? })` → `{ substitution_id }`. Flat body
  (no resource wrapper). `SubstitutionReason` union mirrors backend
  `Substitution::REASONS`.
- `checkins.ts` — `prepareCheckin()`, `createCheckin(input)` → `{ checkin,
  adjustment }`, `listCheckins()`, `listAdjustments()`. `adjustment` is `null`
  when no rule fired; `delta_kcal` is already a percent, `delta_volume` is a
  fraction (×100 for display). Types `Checkin`, `CheckinPrepare`, `Adjustment`,
  `CheckinInput`.
- `injuries.ts` — `listInjuries()` → `Injury[]`, `createInjury(input)` →
  `Injury`, `deleteInjury(id)` (DELETE, no body). Independent of checkins
  (`/profiles/injuries`); a checkin's own `discomfort` field is unused by any
  rule today (R11 reads `Injury`, not `discomfort` — see NUTRI-002).
- `measurements.ts` — `listMeasurements()` → `Measurement[]`,
  `createMeasurement(input)` (POST, body wrapped as `{ measurement: input }`),
  `getProgress({ from?, to? })` → `ProgressSeries`. Types `Measurement`,
  `MeasurementInput`, `ProgressPoint`, `ProgressSeries` (`weight`,
  `adherence`, `performance`, `energy`, each `ProgressPoint[]`).
- `storage.ts` — `saveToken`, `getToken`, `clearToken` (SecureStore on native,
  localStorage on web, under key `nutriforma.jwt`)

## Key schemas
- `User = { id, email, name: string | null, subscription: 'free'|'pro'|'elite', created_at? }`
- `TrainingPlan = { id, starts_on, week, status, sessions: TrainingSession[] }`
- `TrainingSession = { id, day, type, duration_minutes, exercises: PlannedExercise[] }`
- `PlannedExercise = { session_exercise_id, exercise: { id, name, muscle_group }, sets, reps, rpe }`
- `NutritionPlan = { id, week, target_kcal, protein, carbs, fat, meals[] }`
- `Checkin` — mirrors `CheckinSerializer::FIELDS` (backend): id, week, date,
  weight, energy, hunger, sleep, adherence, workouts_done, digest_bloating,
  digest_transit, rpe, performance, discomfort.

## Public exports — other
- `src/auth/context.tsx` — `AuthProvider`, `useAuth(): AuthState`
  (`{ user, hasProfile, loading, signIn, signUp, signOut, refreshProfile }`);
  `hasProfile` is `true`/`false`/`null` (null = unknown → gate fails open);
  the hook throws outside the provider
- `src/components/ui/` — `Button`, `Field`, `OptionGroup`, `TabIcon`, `Collapsible`
- `src/constants/theme.ts` — `Brand` palette · `src/hooks/` — color-scheme/theme hooks
- `src/constants/profile-options.ts` — `Option[]` enums for profile/onboarding
  fields, incl. `INJURY_AREAS` (10 zones, must match backend
  `Rules::InjuryZoneMap::ZONES` 1:1 — see decision)
- `src/features/checkin/` — `scale-labels.ts` (provisional 1-5 scale labels,
  pending expert validation), `format.ts` (percent formatting), `clinical.ts`
  (`needsClinicalDisclaimer` — single source of truth for the clinical
  disclaimer condition; see decision)
- `src/features/progress/line-chart.tsx` — `LineChart({ data: ProgressPoint[],
  color, height? })`, pure presentational component over `react-native-svg`
  (no network logic); handles empty/single-point/zero-range data defensively.
- `src/features/plan/substitution-reasons.ts` — `EXERCISE_REASONS`,
  `MEAL_REASONS` (`Option[]`, subsets of the shared backend reason enum; each
  screen shows only the relevant ones). Used by the plan screen's per-row
  substitution box.

## Dependencies
- Backend `/v1` API. Base URL auto-resolved per env by `base-url.ts`
  (`EXPO_PUBLIC_API_BASE` wins; web/iOS-sim=localhost; android-emu=`10.0.2.2`;
  physical device=LAN IP from Expo `hostUri`; all on port 5002).
- expo-secure-store, expo-router, react-native-reanimated, expo-glass-effect

## Testing
- `jest-expo` (SDK-matched) + `@testing-library/react-native`. Scripts:
  `npm test`, `npm run test:ci`, `npm run typecheck`, `npm run lint`.
- Native deps mocked with `jest.mock` (SecureStore, fetch); no DOM env —
  `localStorage` is stubbed where the web branch needs it.
- CI: `.github/workflows/mobile-ci.yml`, scoped to `mobile/**`, runs
  typecheck + lint + jest on every push/PR. Node pinned via `mobile/.nvmrc`.
- Covered: `api/{client,storage,base-url,exercises,recipes,substitutions}.ts`,
  `auth/context.tsx`,
  `api/measurements.ts`, `api/injuries.ts`, `features/progress/line-chart.tsx`,
  `features/progress/progress-screen.test.tsx` (covers `app/(app)/progress.tsx`),
  `features/injuries/injuries-screen.test.tsx` (covers `app/(app)/injuries.tsx`),
  `features/plan/plan-screen.test.tsx` (covers `app/(app)/plan.tsx` substitution).

## Notes
- Entry gate fails open on unknown profile state — see
  `context/decisions/navigation-gate-fail-open.md`.
- API base URL resolution — see
  `context/decisions/api-base-hosturi-over-platform.md`. Physical devices now
  connect via the host's LAN IP; set `EXPO_PUBLIC_API_BASE` to override.
- Clinical/safety-derived UI conditions live in pure, tested helpers, never
  duplicated inline — see `context/decisions/clinical-logic-single-source-of-truth.md`.
- Testing a component that imports `react-native-reanimated` needs a manual
  Jest mock, not the library's own `mock.js` — see
  `context/gotchas/reanimated-jest-mock-manual.md`.
- Injury zone is a closed selector (chips), not free text, to guarantee every
  declared injury actually excludes exercises — see
  `context/decisions/injury-area-closed-selector.md`.

## Last update: 2026-09-10 — NUTRI-019 (sustituir comida/ejercicio desde la app)
