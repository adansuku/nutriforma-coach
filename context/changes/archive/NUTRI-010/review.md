# Review: NUTRI-010

## Pre-review checks
Deterministic guardrail was run by the orchestrator:
`bash novaspec/guardrails/review-checks.sh NUTRI-010 master` → **exit 0**, but
it is a false pass (see `context/gotchas/review-checks-false-pass-macos.md`):
BSD `awk` blows up on the declared-files check (silently skipped) and there is
no root `package.json`, so lint/test are skipped too. Verified by hand, both
runs (before and after the fixes):

- **Declared files** (`tasks.md` §Files to touch / §New files): all present.
  Screens, features, `theme.ts`, `use-colors.ts`, both layouts,
  `package.json`, `app.json`, the nine new `components/ui/*.tsx` and their tests
  are in the working tree. Deletions (`themed-text.tsx`, `themed-view.tsx`,
  `collapsible.tsx`, `hooks/use-theme.ts`, `hooks/use-color-scheme{,.web}.ts`)
  fall inside the declared `src/components/*` / `src/hooks/*` scope and have no
  remaining references (verified with `grep`; only archived NUTRI-003 docs
  mention the deleted hook historically).
- `npm run typecheck` (in `mobile/`) → clean.
- `npx expo lint` (in `mobile/`) → clean, no warnings.
- `npx jest --ci` (in `mobile/`) → **24 suites, 107 tests, all pass**
  (was 25/109: `card-chip.test.tsx` removed, a hidden-routes test added to
  `tab-bar.test.tsx`).
- `npx expo export --platform web` → succeeded (orchestrator).

Branch has no commits ahead of `master`; everything is in the working tree
(staged/unstaged + untracked), so this review used `git diff HEAD` plus the
untracked files.

## Spec compliance
- [✓] Token values match `docs/08-diseno/diseno-y-ux.md §Sistema visual claro`
  exactly: `background #ffffff`, `surface #f4f6f5`, `border #e8ece9`,
  `track #e1e7e3`, `ink #121a16`, `inkMuted #4a5650`, `green #18c26a`,
  `greenText #087a3e`, `greenSoft #eaf8f0`/`#dff5e8`, `draft` triple
  (`mobile/src/constants/theme.ts:17-33`), locked by
  `mobile/src/constants/theme.test.ts:6-20`.
- [✓] Scales exist and are consumed: `Type` (17 px body, 15 px secondary,
  40/32/26/72 px condensed), `Radius`, `Spacing`, `TouchTarget` (48),
  `ButtonHeight` (56). Contrast assertions for `inkMuted`/`onGreen` in
  `theme.test.ts:32-38` are a good safety net.
- [✓] Barlow 400/500/600/700 + Barlow Condensed 700 loaded at runtime with
  `useFonts`, splash kept up, app never blocks on `fontError`
  (`mobile/src/app/_layout.tsx:17-39`); `userInterfaceStyle: "light"`
  (`mobile/app.json:9`).
- [✓] `Button` (3 variants, pill, 56 px), `Card`, `Chip`, `PhotoCard`,
  `ProgressRing`, `ProgressBar`, `StepBar`, `ScaleOption`, `ScreenHeader`,
  `TabBar` all exist with named exports, no hex, and each has a render +
  role/label test.
- [✓] `Field`/`OptionGroup` reworked on tokens (`field.tsx:8-26`,
  `option-group.tsx:14-56`); `OptionGroup` gained `radiogroup`/`radio` roles,
  `Field` is now 56 px tall.
- [✓] Progress components clamp to 0–1 and treat `NaN`/`Infinity` as 0
  (`progress-ring.tsx:15,26`, `progress-bar.tsx:21`), covered by
  `progress.test.tsx:16-33`.
- [✓] **Blocker 1 fixed — tab bar renders exactly the four tabs.**
  `tab-bar.tsx:22-30` declares a fixed `TABS` list, `tab-bar.tsx:44-47` renders
  from it and looks each route up by name (returning `null` if absent), and
  focus is `route.key === state.routes[state.index]?.key` (`:35,47`). Hidden
  routes in state can no longer be rendered. `tab-bar.test.tsx:16-20` feeds
  the two `href: null` routes and `:51-56` asserts `getAllByRole('tab')` has
  length 4 plus `queryByRole` null for `edit-profile`/`injuries`.
- [✓] **Blocker 2 fixed — no text under 15 px in existing screens.**
  `Type.secondaryStrong` (15 px) now backs every eyebrow/macro/badge/switch/
  step label: `checkin.tsx:271,276`, `plan.tsx:280,293`, `progress.tsx:127`,
  `profile.tsx:44`, `login.tsx:84`, `features/onboarding/wizard.tsx:127`.
  `grep 'Type.label'` returns only `components/ui/tab-bar.tsx:96` and
  `components/ui/chip.tsx:52`.
- [✓] Single sanity sweep: `grep 'fontSize:'` outside `theme.ts` → nothing;
  `grep 'Colors.light|Colors.dark'` outside `theme.ts`/`use-colors.ts`/tests →
  nothing; the only hex literals left are in `theme.test.ts` and a colour prop
  in `features/progress/line-chart.test.tsx`. No `fontWeight` anywhere.
- [✓] *Reduce Motion*: `PhotoCard` gates its image fade on
  `useReducedMotion()` (`photo-card.tsx:3,20,29` → `transition={reduceMotion ? 0 : 150}`),
  matching `progress.tsx:24,81`. No other component animates.
- [~] `Chip` labels use 14 px (`chip.tsx:52` → `Type.label`, whose comment says
  "tab bar labels and compact chips"), while the design doc only authorises
  14 px for tab-bar labels and sets 15 px as the non-body minimum. Non-blocking
  here (the success criterion is about existing screens, and no screen composes
  `Chip` yet), but it should be settled when NUTRI-014 starts using it —
  either bump chips to `secondaryStrong` or amend the doc.
- [~] Naming deviations from the proposal's token list, both documented in
  code and faithful to the doc's per-use values: `Typography` → `Type`
  (`theme.ts:77`), and `draft`/`greenSoft` split into
  `draftBg|draftChip|draftText` and `greenSoft|greenSoftStrong`
  (`theme.ts:26-31`). Extra tokens (`onGreen`, `danger`, `overlay`) are
  justified by the doc and existing error styling.

## Conventions
- Single theming path now: `useColors()` returns `Colors.light`
  (`hooks/use-colors.ts:1-10`, with a comment explaining light-only MVP 1),
  every primitive in `components/ui/*` reads it (`grep -L useColors` leaves
  only `tab-icon.tsx`, which renders no colour of its own), and no component
  or screen touches `Colors.light.*` directly. This removes the half-dark web
  risk flagged in the first pass.
- Dead code removed as declared: `card-chip.test.tsx` is gone (covered by
  `card.test.tsx` + `chip.test.tsx`), and the now-unused `Fonts`,
  `ThemeColor`, `BottomTabInset`, `MaxContentWidth` exports and the
  `use-theme` / `use-color-scheme*` hooks are deleted with no dangling imports.
- `plan.tsx` plain language matches the doc: "Cambiar" (`:70,155`) and
  "Hidratos" (`:256`), with `plan-screen.test.tsx` updated to the new label —
  no test was left asserting the old copy.
- Style is consistent with the repo: single quotes, local `type Props`,
  `StyleSheet.create` at the bottom, `@/` alias across folders, no `any`, no
  new `eslint-disable`, no stray logs. Tests mirror the existing
  `@testing-library/react-native` + `getByRole` style, and the new tab-bar
  test documents *why* the hidden routes are in the fixture.
- Minor: screen styles still mix tokens with raw numbers
  (`padding: 18/20/14`, `gap: 12/14` — e.g. `checkin.tsx:269`,
  `plan.tsx:278-289`, `progress.tsx:125`). Not a success-criterion
  violation (only hex and font sizes are banned), but the "no loose values"
  goal only holds for the new primitives.

## Decisions
- `clinical-logic-single-source-of-truth`: **no conflict**. `checkin.tsx` only
  changed colours/sizes; `needsClinicalDisclaimer` is still imported once
  (`checkin.tsx:9`) and called once per data source — live form
  (`checkin.tsx:145`, rendered at `:252`) and persisted outcome
  (`checkin.tsx:137`, rendered at `:186`).
- `navigation-gate-fail-open`: **no conflict**. `(app)/_layout.tsx:9-12` keeps
  `loading → null`, `!user → /login`, and only `hasProfile === false` →
  `/onboarding`.
- `lint-debt-fix-dont-silence`: **no conflict**. No new `eslint-disable`,
  `@ts-ignore` or rule change. The four
  `eslint-disable react-hooks/set-state-in-effect` comments still present
  (`progress.tsx:44`, `checkin.tsx:86`, `injuries.tsx:41`, `plan.tsx:206`)
  are byte-identical on `master` — pre-existing, not introduced here.
- No other live decision governs this surface (checked all of
  `context/decisions/*.md`, excluding `archived/`).

## Risks
- The custom tab bar stays visible with **no selected tab** while a hidden
  route is focused (`/injuries`, `/edit-profile`): `activeKey` will not match
  any entry in `TABS` (`tab-bar.tsx:35,47`). This is the trade-off of the
  fixed list and is acceptable for now, but NUTRI-014 should decide whether
  those screens hide the bar or keep the profile tab highlighted.
- `Chip`'s 14 px labels (see Spec compliance) are the one place where the
  typographic minimum still depends on interpretation; cheap to settle before
  the components get composed into screens.
- The reduce-motion branch of `PhotoCard` is not exercised by tests
  (`photo-card.test.tsx` only renders with the jest mock's default `false`),
  same shape as the NUTRI-009 chart animation — manual check per
  `proposal.md`.
- `useColors()` no longer subscribes to anything, so if dark mode ever ships
  the hook name promises reactivity it will not deliver; `theme.ts:9-11` still
  says "the theme hooks stay generic". One-line comment fix, no behaviour
  impact today.
- The nine new primitives are still not composed into screens (expected:
  NUTRI-014…018), so their real layout only has unit coverage. The tab-bar
  regression from the first pass is now covered by a test, which was the
  important gap.
- Guardrail blind spot persists: `review-checks.sh` will keep reporting green
  without checking declared files on macOS (known, documented in
  `context/gotchas`).
- Safety net from `tasks.md` was honoured: baseline green, existing screen
  suites (`plan`, `progress`, `injuries`, `checkin`) still pass after the
  token rename and the copy change, and no token alias/back-compat
  shim was left behind (`grep` for `textSecondary`, `backgroundElement`,
  `greenDeep`, `forest` returns nothing).

## Blockers
None.

## Suggestions
- Decide `Chip`'s label size (14 vs 15 px) when composing it into NUTRI-014;
  if 15 px wins, `Type.label` becomes tab-bar-only and the doc comment in
  `theme.ts` should drop "and compact chips".
- Add a test that mocks `useReducedMotion()` returning `true` and asserts
  `PhotoCard` renders `transition={0}` (or no fade). `PhotoCard` now imports
  reanimated, so the existing `jest.reanimated-setup.js` already covers the
  module wiring.
- `ScreenHeader` calls `router.back()` unconditionally (`screen-header.tsx:18`);
  on a deep-linked screen with no history that is a no-op. Consider
  `router.canGoBack() ? router.back() : router.replace('/')` when it gets wired
  into screens.
- Update the `theme.ts:9-11` header line ("the theme hooks stay generic") to
  match `useColors()` being a light-only accessor, so the next reader doesn't
  look for scheme reactivity that was deliberately removed.
- Keep screen spacing on the `Spacing` scale when those screens are redesigned
  in NUTRI-014…018 — the primitives are consistent today, the screens are not.

## Verdict
✓ Ready for /nova-wrap
