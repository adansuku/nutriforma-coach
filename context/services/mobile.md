# mobile

## Purpose
Expo / React Native app (TypeScript) — the athlete-facing client: sign-in,
plan viewing, weekly check-in and progress. Exports to web if needed.

## Routes (expo-router, file-based, typed routes on)
- `src/app/_layout.tsx` — root: loads Barlow fonts, then wraps in `AuthProvider`
- `src/app/login.tsx` — public
- `src/app/forgot-password.tsx`, `src/app/reset-password.tsx` (`?token=`, landing of
  the reset email) — public (NUTRI-033). They share `features/auth/auth-shell.tsx`
  with login; a reset calls `endSession()` (local only, the server revoked the JWT)
- `src/app/index.tsx` — entry gate → welcome / coach notice `/coach-web`
  (`role: coach`, no profile needed) / onboarding / app (see gate decision)
- `src/app/onboarding.tsx` — medical disclaimer gate (NUTRI-035), then the new-user profile wizard; auto-generates plans then → plan
  (skipped for coach-managed users, NUTRI-044); a coach account → `/coach-web`.
  «Cerrar sesión» on every step via the wizard's `headerAction` (→ `/login`,
  NUTRI-106)
- `src/app/join/[code].tsx` — public deep link (`nutriforma://join/<code>`):
  invitation preview; accept when signed in, register-with-code otherwise
- `src/app/(app)/` — authed group: `plan` (tab label "Hoy", view + per-row
  substitution), `checkin`, `progress`, `profile`, `edit-profile` (screen in
  `features/onboarding/edit-profile-screen.tsx`) and `injuries`, `coach` («Tu entrenador», NUTRI-044) and `meal-times` («Horario
  de comidas», NUTRI-023) (hidden, `href: null`). `_layout.tsx` gates on session +
  profile and uses the custom `TabBar`; it sends coach accounts to `/coach-web`.
- `src/app/coach-web.tsx` — coach notice (NUTRI-074). The app is athlete-only
  (owner decision 2026-12-17); the coach panel is the web `/admin/panel`
  (NUTRI-073). Screen in `src/features/coach-web/`: «Cuenta de entrenador»,
  title, body, the address `${API_BASE}/admin` as selectable text, «Abrir el
  panel web» (`Linking.openURL`, a rejection is ignored) and «Cerrar sesión»
  (→ `/welcome`). Guest → `/login`, athlete → `/`. i18n `coachweb.*`. No coach
  screens are built in the app (the NUTRI-050 `(coach)` panel was deleted).

- Navigation and structure (NUTRI-111):
  - `components/ui/tab-bar.tsx` has `PARENT_TAB` / `tabOf(routeName)`: each hidden
    route maps to the tab it hangs from (Perfil for edit-profile, injuries, goal,
    meal-times, legal, privacy, notification-preferences, coach; Hoy for notices,
    messages and the training/nutrition/exercise/recipe details). The pill marks
    the parent tab. Add new hidden routes to `PARENT_TAB`.
  - The detail routes (`training/[id]`, `nutrition/[id]`, `exercise/[id]`,
    `recipe/[id]`) are declared hidden (`href: null`) in `(app)/_layout.tsx`, so
    they get the transition and a parent tab.
  - `ScreenHeader` owns the top safe area (`hooks/use-top-inset.ts`) and a
    `showBack` prop (false on the 4 root tabs: Hoy, Check-in, Progreso, Perfil).
    Screens no longer set their own `paddingTop`. Loading/error states render the
    same header. The welcome and `/coach-web` screens still use fixed top padding.
  - Perfil is in sections: «Mi plan» (Datos y deporte, Objetivo, Lesiones, Horario
    de comidas), «Mi entrenador» (Tu entrenador; Mensajes only with a coach),
    «Avisos y privacidad» (Avisos, Preferencias, Aviso legal, Privacidad y datos)
    and «Cuenta» (Cerrar sesión).
  - `AuthShell` takes `backFallback` (login → `/welcome`; reset-password always
    offers «Volver a iniciar sesión»).
  - `features/hoy/hoy.ts` helpers: `trainingTitle(plan, session, today)` («Entreno de
    hoy» only for today, else «Entreno del lunes 19»), `weekSessions` (sessions for
    the chips in the training detail) and `nextSession` (rest-day card «Próximo
    entreno»). Training detail: completed notice + «¿Cómo ha ido?» + «Desmarcar» at
    the top, the fixed footer only while pending. Check-in: coach review card goes
    below question 1; the result has «Volver a Hoy».

- Back (NUTRI-105): tabs use `backBehavior="history"`; `hooks/use-go-back.ts`
  falls back to Perfil (or the `ScreenHeader` `fallback`) with no history — see
  `app-back-via-tab-history`.
- Web (NUTRI-105): `app/+html.tsx` (`lang="es"`), `components/page-title.tsx`
  (one title per route; add new routes to `PAGE_TITLE_KEYS`, a test enforces
  it), `app/+not-found.tsx`.

## Public exports — `src/api/`
- `client.ts` — `request<T>(path, { method, body, auth })`, re-exports `API_BASE`,
  `class ApiError extends Error { status }`. Prefixes `/v1`, sets JSON headers,
  attaches the bearer token, captures refreshed tokens from the `Authorization`
  response header, maps `{ error }` bodies to `ApiError`. Sends the device zone
  (`deviceTimeZone()`, IANA) as `X-Time-Zone` on every request (NUTRI-023).
- `base-url.ts` — `resolveApiBase({ env, platform, hostUri, isDev })` (pure) +
  `API_BASE` (see decision).
- `auth.ts` — `register(email, password, name, invitationCode?)`, `login(email, password)`,
  `me()`, `logout()` → `User` (`role`, `coach: CoachLink | null`, NUTRI-044).
  The API's `memberships` is not mapped: the app only reads `role`.
- `coach.ts` — `getCoach()`, `unlinkCoach()`, `previewClientInvitation(code)`,
  `acceptClientInvitation(code)` (NUTRI-044); UI in `src/features/coach/`. The
  preview sends the token and reads `viewer_relation` (NUTRI-105: own/team
  invitation, no accept)
- `profile.ts` — `getProfile()` (404→null), `createProfile(input)`,
  `updateProfile(input: ProfileUpdate)` (partial; `body_fat_pct: null` clears it),
  `updateMealTimes(partial)` → `Profile` (with the full
  `meal_times`, NUTRI-023). `ProfileInput.diet_prefs`/`allergies` are `string[]`
  of closed values; the wizard always sends both, empty included (NUTRI-067);
  edit-profile sends only changed fields
- `plans.ts` — `latestTrainingPlan()`, `generateTrainingPlan()`,
  `latestNutritionPlan()`, `generateNutritionPlan()`. Rows carry
  `completed`/`completed_at`; `NutritionPlan.intake_by_day: DayIntake[]` (NUTRI-024).
  Both plans carry the backend calendar (`PlanCalendar`: `ends_on`, `today_day`,
  `period`, `days`) and each session/meal its `date`; meals also `time`, already
  ordered by day then time (NUTRI-023). `NutritionPlan.unfilled_meals`
  (`{ day, type }[]`) only comes in the generate response; Hoy shows the
  «Faltan algunas comidas» notice when it is non-empty (NUTRI-067)
- `completions.ts` (NUTRI-024) — `completeExercise`/`uncompleteExercise`,
  `completeSession`/`uncompleteSession`, `completeMeal`/`uncompleteMeal` (PUT /
  DELETE `…/completion`, idempotent). Exercise response includes the session
  state; meal response includes `intake` (`DayIntake`) of its day.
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
  `ProgressSeries` (`weight`, `adherence`, `performance`, `energy`, `compliance` — NUTRI-025: streak, Mon-Sun `week`, 8 `weeks`; rendered by `features/progress/compliance.tsx`: `StreakBlock` in Hoy, `ComplianceBlocks` in Progress)
- `storage.ts` — `saveToken`, `getToken`, `clearToken` (SecureStore native,
  localStorage web, key `nutriforma.jwt`); `saveItem`, `getItem` for other keys

## Key schemas
- `User = { id, email, name: string | null, subscription: 'free'|'pro'|'elite', role?: 'athlete'|'coach', coach?: CoachLink | null, created_at? }`
- `TrainingPlan = PlanCalendar & { id, starts_on, week, status, days: TrainingDay[], sessions: TrainingSession[] }`
- `TrainingSession = { id, day, type, duration_minutes, exercises: PlannedExercise[], name?, notes?, guide?: SessionGuide | null }` (NUTRI-107: guide texts come translated from the API)
- `PlannedExercise = { session_exercise_id, exercise: { id, name, muscle_group }, sets, reps, rpe }`
- `NutritionPlan = PlanCalendar & { id, week, target_kcal, protein, carbs, fat, days: NutritionDay[], meals[] }`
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
  `ScaleOption`, `ScreenHeader`, `TabBar`, `Field`, `OptionGroup`,
  `MultiOptionGroup` (NUTRI-067 — same chips, several values,
  `accessibilityRole="checkbox"`), `TabIcon`,
  `CheckButton` (NUTRI-024 — round 48 px "done" check, pop animation unless
  Reduce Motion). NUTRI-106: `Field` takes `error` (shown and announced below);
  `Field`, `OptionGroup`, `MultiOptionGroup` and `SportPicker` take `onSurface`
  (inside a surface card); `Button`/`TextButton` take `accessibilityLabel` for
  repeated visible labels
- `src/constants/theme.ts` — `Colors` (light + dormant dark map), `Brand`,
  `Type` (body 17 / secondary 15 / label 14), `Radius`, `Spacing`,
  `TouchTarget` 48, `ButtonHeight` 56, `AppMaxWidth` 560 (root layout and each
  `Modal` sheet; a new `Modal` must cap itself). Light only in MVP 1 — see decision.
- Sport step (NUTRI-108): `features/onboarding/sport-picker.tsx` +
  `use-sports.ts` read `GET /sports` (`api/sports.ts`); no fixed sport list in
  the app. Grid, search above 8, hint when `engine_supported` is false.
  Hoy keeps the nutrition plan and shows the reason on a training 422.
- `src/features/onboarding/fields.ts` (NUTRI-106) — shared by wizard and edit
  screen: `Draft`, `RANGES`, `isValidNumber`, `rangeError`, `draftFromProfile`,
  `sameValue`, `changedPayload`. Change ranges only here.
- `features/onboarding/edit-profile-screen.tsx` (NUTRI-106) — one scroll, four
  sections (personal data, goal, training, diet), each with Guardar/Descartar
  only when changed; reloads on every focus, so unsaved drafts are dropped.
  Coach-managed users get their own notice (`isCoachManaged`); changing only
  `food_aversions` (NUTRI-041) or `secondary_goal` (NUTRI-042, optional free
  text in the goal step and goal section, max 120, null clears it) shows no
  plan notice, as neither regenerates.
- `features/goal/goal-screen.tsx` + `dates.ts` (NUTRI-028; NUTRI-115: option
  `competition`, first unless the sport is trail/road; waits ≤ 1.5 s for the
  profile and never reorders later) — `/(app)/goal`:
  stepwise create/edit/delete of the soonest active date-bound goal (event,
  date dd/mm/yyyy, starting level). Reloads on every focus (Tabs keep it
  mounted); an existing goal opens on the summary. Viability warning shown verbatim after save
  (never blocks). Progress card shows `current_phase` label; Profile row
  «Objetivo con fecha» links here.
- `src/constants/profile-options.ts` — `Option[]` enums incl. `INJURY_AREAS`
  (10 zones, must match `Rules::InjuryZoneMap::ZONES` 1:1). `DIET_PREFS` /
  `ALLERGIES` (NUTRI-067): closed values synced by hand with
  `Profile::DIET_PREFS` / `Profile::ALLERGIES`, labels via i18n
  (`profile.diet.*`, `profile.allergy.*`, `marisco` = «Pescado y marisco»);
  `translateOptions`, `knownValues` (unknown stored values are not shown; they
  stay stored unless that field is changed)
- `src/features/hoy/` — `hoy.ts`: reads the backend calendar, never computes
  the day (`planToday`, `planPeriod`, `weekOverview` → current / finished /
  upcoming, `sessionForDay`, `mealsForDay`, `planDays`, `defaultDay`,
  `weekdayInitial`, `mealHeading` «Desayuno · 8:00»), `plannedKcal`, `intakeForDay`
  (backend `intake_by_day`, null on old payloads), `needsCheckin` (7 days),
  `longDate`, `formatNumber`, meal/session labels. `(app)/plan.tsx` is the Hoy
  panel and refetches on focus.
- `src/features/checkin/` — `scale-labels.ts` (provisional 1-5 labels, pending
  expert validation), `format.ts`, `clinical.ts` (`needsClinicalDisclaimer`)
- `src/features/progress/line-chart.tsx` — pure `LineChart` over `react-native-svg`
- `src/features/plan/substitution-reasons.ts` — `EXERCISE_REASONS`, `MEAL_REASONS`
- `src/features/plan/substitution-sheet.tsx` — bottom sheet: alternatives as
  PhotoCards, optional reason chips, Confirmar/Cancelar. Remount per item
  (`key`) so state never leaks between openings.
- `src/features/plan/completion.ts` — pure helpers for the done state
  (`isDone`, `pendingExercises`, `withExerciseState`, `withSessionState`,
  `withMealState`, `withDayIntake`); `use-in-flight.ts` — `useInFlight()`, per-key in-flight set
  so a check can't be double-sent. Marking is optimistic with rollback + i18n
  error (`common.completionError`).
- `(app)/training/[id].tsx` — workout detail (header photo, duration/intensity/
  material, numbered exercises with rest, change per exercise). NUTRI-024:
  `CheckButton` per exercise, «Ahora» chip on the first pending one, sticky
  footer «Siguiente: …» / «Terminar: …» (marks current, scrolls to next),
  «Marcar entreno como hecho» for sessions without pending exercises,
  «Entreno completado» + «Desmarcar entreno».
- `(app)/nutrition/[id].tsx` — meal day (ring, macro bars consumed/target from
  `intake_by_day`/`intake`, meal cards with tags, change per meal, `CheckButton`
  per meal, «Hecha ·» when done). NUTRI-023: `DaySelector`
  (`src/features/nutrition/day-selector.tsx`, L–D pills in plan order, dot on
  today) under the header; defaults to `today_day` or day 1.
- `(app)/recipe/[id].tsx`, `(app)/exercise/[id].tsx` (NUTRI-026) — how to do it,
  opened from «Ver receta» / «Ver cómo» (meal/session row passed as params).
  Grams = `quantity_g × servings / base_servings`; `instructionSteps` splits the
  text into steps and drops typed markers («1. »). Content is keyed by the params
  because the routes stay mounted; a substitution goes back to the list screen.
- `src/features/legal/` (NUTRI-035) — `DisclaimerGate` (two mandatory boxes: read +
  no eating disorder), `LegalLinks` (`EXPO_PUBLIC_TERMS_URL` / `EXPO_PUBLIC_PRIVACY_URL`)
  and `legal.ts`: acceptance stored on the device per user id (version + date; bump
  `DISCLAIMER_VERSION` to ask again). Not on the backend until NUTRI-034.
  `(app)/legal.tsx` is the permanent screen, from Perfil › Legal.
- `(app)/meal-times.tsx` — «Horario de comidas» (NUTRI-023), from Perfil › Mis
  datos: four HH:MM fields (`src/features/meal-times/`), saves only
  `meal_times` (no regeneration).
- `(app)/checkin.tsx` — pre-fills `workouts_done` from `prepare` and shows
  «Has marcado N en la app».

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
- El día del plan lo calcula el backend (`today_day`, `period`, `days`) con la
  zona de `X-Time-Zone` — `plan-calendar-in-backend-tz-header`.
- Injury zone is a closed selector — `injury-area-closed-selector`.
- Diet and allergies are closed multi-select chips in the onboarding wizard
  and in `edit-profile`; a `422` from `/profiles` shows the backend's
  message, any other error the i18n one — `diet-allergies-closed-values`.

## Coach review of check-ins (NUTRI-061)

`features/checkin/review-card.tsx` shows `review` from `/v1/checkins`: pending
(«Tu entrenador lo revisará», no proposal), applied, modified, discarded and
superseded, with the coach comment. The check-in screen shows it on top for the
latest check-in (refetched on tab focus, since the tab stays mounted) and in the
result after sending. `review` is null for solo athletes: nothing changes for them.

## Notice preferences (NUTRI-059)

`src/app/(app)/notification-preferences.tsx` (route `/(app)/notification-preferences`,
`api/notification-preferences.ts`, `features/notices/preferences.ts`): one card
per kind with two switches, «En la app» and «Por correo» (push has none until
NUTRI-038). Optimistic save, rolled back with an alert on error. Reached from
Avisos («Preferencias de avisos») and from Perfil. New notice kinds
`plan_assigned`, `plan_updated`, `coach_comment` in `features/notices/notices.ts`.

## Messages (NUTRI-060)

`src/app/(app)/messages.tsx` (`features/messages/`, `api/messages.ts`): thread with
polling (`use-thread.ts`, every `poll_interval_seconds`), composer, anchored chip
(«Sobre tu entreno») that opens the session or meal, read-only when the link ended.
`MessagesButton` with unread badge in the Hoy header, shown only with a coach.
Notice kind `message_new` opens the screen.

## Motion, accessibility and feedback (NUTRI-113)

- `hooks/use-motion.ts` (`useMotion()`: `reduceMotion`, `duration`, `timing`,
  `entering.{fade,slideUp,pop,sheet}`, `exiting.fade`; presets undefined under
  Reduce Motion) over the `Motion` tokens; `Pressed`/`Disabled`/`FocusRing` tokens
  and colour `control` (pending rings, switch off track) in `constants/theme.ts`.
  Decision `app-motion-helper-and-haptics`.
- `lib/haptics.ts` (`hapticLight` on marking done in `CheckButton`, `hapticSuccess`
  on a completed day; no-op on web). `lib/masks.ts` (`maskDate`, `maskTime`, decimal
  helpers); `lib/focus-heading.ts` moves screen-reader focus to the new step question.
- New primitives: `Sheet` (measurement and substitution sheets), `NumberStepper`
  (check-in and measurement weight, always editable), `SwitchControl` and
  `SettingRow checked`, `OptionChip`, `focus-ring.ts` (web keyboard focus),
  `features/auth/password-field.tsx`. `Button` uses `minHeight`; pressable chips and
  text buttons are 48 px.
- Hoy feedback: `features/hoy/day-feedback.ts` (`snapshotDay`, `diffDay`) compares
  the day across focus refetches; newly done items pop, the ring tweens
  (`use-tweened-value.ts`), a completed day shows «¡Día completado!» and pops the
  streak. `features/plan/change-notice.ts` carries the «cambio hecho» notice back
  from exercise/recipe detail.
- Confirmations with `ConfirmBlock`: unmark a rated session, sign out, delete an
  injury. Edit-profile and meal-times keep dirty drafts on refocus (notice
  «Tienes cambios sin guardar»). Messages composer: Enter sends on web
  (`composer-keys.ts`). Progress: compliance (always 8 weeks) in its own section
  above the ranged charts.

## Last update: 2026-12-21 — NUTRI-113 (motion, accessibility, feedback)

## Coach plan and feedback (NUTRI-054)

Hoy lists every session of the day; the session screen shows coach notes and
`prescription`, RPE + comment once done and «No la he hecho»
(`api/feedback.ts`, `features/plan/session-feedback.tsx`). «Cambiar» is hidden
when `allow_substitutions` is false. Meal kcal come from the backend.
- NUTRI-034: register needs the consent checkbox (`login.consent`); `(app)/privacy.tsx`
  "Privacidad y datos" (from Perfil › Legal) exports the data (`features/privacy/share-export.ts`, a JSON file via `expo-file-system` + `expo-sharing`)
  and deletes the account with password confirmation, then signs out. `api/account.ts`.

## Week PDF (NUTRI-039)

`features/plan/week-pdf-button.tsx` (`WeekPdfButton`, at the end of `(app)/plan.tsx`, hidden
without a plan or when the week is `finished`) and `features/plan/plan-pdf.ts`
(`pdfRange(plans)`: the week Hoy shows, `null` -> the API uses the current week;
`openPlanPdf`). `api/plans.ts#getPlanPdf` calls `GET /v1/plans/pdf`. Web: opens a blank tab
within the tap (popup blockers), then loads the object URL (or downloads if blocked); phone:
the share sheet through `shareFile` (`features/privacy/share-export.ts`, mime
`application/pdf`). 422 shows the API message; any other error `pdf.error`. Texts `pdf.*` in
`i18n/es.ts`.
