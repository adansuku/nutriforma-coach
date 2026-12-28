# Review: NUTRI-018

> Re-review after the three blockers were fixed.
>
> `review-checks.sh` still exits 0 by false-passing on this machine (macOS `awk`
> lacks capture groups, so the "Files to touch" check is skipped; there is no
> root `package.json`, so lint/test are skipped). Verified by hand again:
> declared files are all in the diff (untracked `welcome.tsx` and
> `wizard.test.tsx` included), `mobile` has 31 suites / 153 tests passing,
> `typecheck` and `lint` clean. Backend untouched.

## Spec compliance
- [✓] One question per screen, 13 steps: `mobile/src/features/onboarding/wizard.tsx:45-59` renders a single `Step`; `:108-116` draws `StepBar` + «Paso X de 13» + question.
- [✓] «Siguiente» blocked until valid: `wizard.tsx:82-92`, button `:150-152`; bounds 14–100 / 30–300 / 120–230 / 1–7 / 10–180 / 3–60 unchanged in behaviour.
- [✓] «Atrás» keeps answers: state lives in the draft (`wizard.tsx:74-77`, `:143-145`); covered by `wizard.test.tsx:29-39`.
- [✓] Optional steps skippable: `wizard.tsx:56-58`, `:89-90`, `:137-139`; exercised in `wizard.test.tsx:110-113`.
- [✓] Same submit payload (10 required fields): `wizard.tsx:94-104`; `onboarding.tsx:23-25` still does `createProfile` → generate plans → Hoy (`proposal.md:53`).
- [✓] Welcome screen (brand, value prop, 3 icon benefits, 2 actions): `mobile/src/app/welcome.tsx:27-67`; title matches canvas §1.2 (`docs/08-diseno/canvas.md:14`).
- [✓] No photo on welcome: documented gap (`proposal.md:31-35`); `docs/08-diseno/imagenes.md` has no welcome/hero portrait asset, so the brand mark is the right call.
- [✓] Entry gate → welcome when signed out: `mobile/src/app/index.tsx:24`; screen registered in `mobile/src/app/_layout.tsx:44`.
- [✓] Signed-in users cannot stay on welcome: guard in `welcome.tsx:23-25` redirects to the app; `(app)/_layout.tsx:11-13` re-checks session and profile, so the guard cannot strand anyone.
- [✓] Login `?mode=register` + copy via `t()` + medical notice: `mobile/src/app/login.tsx:18`, `:49-72`; notice per canvas §1.7 (`canvas.md:19-20`).
- [✓] Shared wizard works prefilled for edit-profile: `edit-profile.tsx:41-54` maps every field to a string, optional blanks stay skippable, `submitLabel` renders on step 13 (`wizard.tsx:148`); new regression test at `wizard.test.tsx:76-88`.
- [✓] **B1 closed** — comma decimals: one `numeric()` helper (`wizard.tsx:61-63`) is now used by validation (`inRange`, `:65-70`) and submit (`:94-100`), with `integer: true` for age/days/minutes (`:84`, `:87-88`). `Number('75,5') → 75.5` end to end; covered by `wizard.test.tsx:50-74`.
- [✓] **B2 closed** — benefit copy is now «Recetas sencillas con sus macros a la vista.» (`mobile/src/i18n/es.ts:64`), which the recipe payload supports (kcal, protein, carbs, fat in `docs/03-api/contrato-api.md:133`). No unsupported pantry/ingredient claim remains.
- [✓] **B3 closed** — the prose placeholders are now keys: `login.namePlaceholder` / `login.emailPlaceholder` (`es.ts:73-74`, used at `login.tsx:56-58`) and `onboarding.dietPlaceholder` / `onboarding.allergiesPlaceholder` (`es.ts:104`, `:107`, used at `wizard.tsx:57-58`). Numeric placeholders are digits or `—` (`wizard.tsx:47-56`).
- [~] Footer still differs from canvas §2.5 («Siguiente» a ancho completo): `wizard.tsx:142-154` keeps «Atrás» and «Siguiente» inline, while the sibling check-in flow stacks full-width buttons (`checkin.tsx:317-351`). Visual deviation, not a functional miss.
- [~] Welcome subtitle still uses `Type.body` (17 px) instead of the `secondary` token canvas §1.3 asks for (`welcome.tsx:83`, `canvas.md:15`).
- [~] «Gate lleva a la bienvenida» only applies to `index.tsx`; `(app)/_layout.tsx:11` and sign-out (`(app)/profile.tsx:30`) still go to `/login`. Defensible (session expiry ≠ first visit), just undocumented as deliberate.

## Conventions
- Fixes match the surrounding style and the existing precedent for comma input (`checkin.tsx:211`, `progress.tsx:102`); `numeric()` is small and shared instead of duplicated.
- `Step.placeholder` is typed `string` and now carries both i18n keys and literal digits, resolved with `t(current.placeholder as Key)` (`wizard.tsx:37`, `:57-58`, `:132`). It works (`t('30')` falls back to `"30"`) but the cast removes the compile-time key check: a renamed or mistyped key would silently render as raw key text in the placeholder. Typing the field as `Key` and adding `onboarding.agePlaceholder`… (or keeping numeric placeholders outside `t()`) would close that gap.
- `hideLabel` (`mobile/src/components/ui/option-group.tsx:11-12`, `:23-26`) is minimal and correctly scoped, but hiding the label leaves the radiogroup with no accessible name: `wizard.tsx:119-125` should still pass `accessibilityLabel={t(current.title)}` even when the text is hidden.
- The step question (`wizard.tsx:116`) has no `accessibilityRole="header"`, unlike `ScreenHeader` (`mobile/src/components/ui/screen-header.tsx:31`); a screen reader gets no heading per step.
- `StepBar`'s accessible label is hardcoded Spanish (`mobile/src/components/ui/step-bar.tsx:24`) and repeats the visible «Paso X de 13» (`wizard.tsx:110-112`), so the count is announced twice. Violates `docs/04-stack/i18n.md:49`; the file is outside the declared scope, so not blocking.
- Pre-existing hardcoded errors remain in the same flow: `mobile/src/app/onboarding.tsx:30` and `edit-profile.tsx:53`. Not introduced here.
- Chip labels remain outside i18n in `mobile/src/constants/profile-options.ts:9-31`; pre-existing and shared by several screens, correctly not touched.
- No dead code, unused imports or stray logs; lint/typecheck confirm.

## Decisions
- `navigation-gate-fail-open` (`context/decisions/navigation-gate-fail-open.md`): preserved — `index.tsx:23-26` still fails open on `hasProfile === null`, and the new welcome guard keys on `user` only, so it cannot send a profile-less user past onboarding (`(app)/_layout.tsx:12`).
- `light-only-theme-mvp1`: respected; only existing `useColors()` tokens are used.
- `lint-debt-fix-dont-silence`: respected; no `eslint-disable` added, lint green.
- `catalog-images-stock-urls` / `docs/08-diseno/imagenes.md`: no conflict; governs catalogue images, and the welcome photo gap is recorded in `proposal.md:31-35`.
- No other live decision is contradicted.
- Note (pre-existing, not introduced): `login.tsx:37` still renders `ApiError.message` verbatim, contradicting the backend/mobile text ownership rule in `docs/04-stack/i18n.md:12-16`. Preserved on purpose by the ticket ("mismo contrato") — worth its own ticket.

## Risks
- The comma/integer mismatch is gone, but test depth is uneven: `wizard.test.tsx:50-74` only asserts `objectContaining({ weight: 75.5 })`, and there is no test that age/days/minutes reject decimals, nor a body-fat comma case (`18,5`). The prefilled test (`:76-88`) checks the prefill and one transition, not the final payload or `submitLabel`.
- No `KeyboardAvoidingView` and no `returnKeyType`/submit action in the wizard (`wizard.tsx:115-154`); with a numeric keyboard open on Android the fixed footer can be covered, forcing a dismissal tap on each of the 5 numeric steps.
- `welcome.tsx:23-25` renders before `user` resolves if the screen is opened directly (deep link/web) while the session is still loading, so a signed-in user can see a brief flash of the welcome screen before the redirect. The normal cold start goes through `index.tsx`, so this is edge-only.
- No test covers `welcome` at all — neither the guard nor the two actions. Route docs also still drift: `context/services/mobile.md` lists `index → login / onboarding / app` and omits `welcome` (wrap-time service-context update).
- Range values remain client-only: neither `docs/02-datos/esquema-bd.md` nor `backend/app/models/profile.rb` constrains them, so 14–100 / 30–300 / … live solely in `wizard.tsx:84-89`.

## Blockers
- None.

## Suggestions
- Give the chip group its question as `accessibilityLabel` and mark the step question `accessibilityRole="header"`; drop the duplicate step announcement by letting `StepBar` own the count (or passing the translated label in).
- Align the footer with canvas §2.5 and with check-in: full-width «Siguiente», «Atrás» below or above it.
- Use `Type.secondary` for the welcome subtitle so it stays a one-liner per canvas §1.3.
- Type `Step.placeholder` as `Key` (or split literal placeholders from translated ones) instead of casting at `wizard.tsx:132`.
- Add tests for: integer rejection on age/days/minutes, body-fat `18,5`, each numeric bound, a submit with optional fields filled, a double press while `loading`, and the welcome guard/actions.
- Document the chosen numeric ranges, since the client is their only source of truth.
- Decide whether `_layout`/sign-out should also lead to `welcome`; if not, note the asymmetry so the next reader does not "fix" it by accident.

## Verdict
✓ Ready for /nova-wrap
