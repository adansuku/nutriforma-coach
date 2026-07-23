# Review: NUTRI-003

## Pre-review checks
Ran the actual CI commands locally against the working tree (uncommitted):
- `npm run typecheck` → clean, no output.
- `npm run test:ci` → **4 suites / 27 tests green** (storage, client, base-url, auth/context).
- `npm run lint` → clean (no findings).
- `package-lock.json` churn ignored as instructed (generated; +9924/−2246 lines from the new devDeps).

All three CI gates the workflow runs pass locally, matching the proposal's success criteria.

## Spec compliance
Every item in `proposal.md` is implemented:
- **Runner**: `jest-expo@~57.0.2` (SDK 57 match), `@testing-library/react-native@^13.3.3`, `@types/jest`, `react-test-renderer@^19.2.3` pinned to the project React — `mobile/package.json:31-40`.
- **Scripts**: `test`, `test:ci` (`jest --ci`), `typecheck` (`tsc --noEmit`); `lint` pre-existing — `mobile/package.json:48-51`.
- **Jest config**: `preset: jest-expo` + `setupFilesAfterEnv` in package.json — `mobile/package.json:52-57`. `transformIgnorePatterns` correctly inherited from the preset (not re-declared), which is fine.
- **tsconfig**: `exclude` of `*.test.ts(x)` removed; `.test.ts` back under `tsc` — `mobile/tsconfig.json`.
- **`.nvmrc`** = `22` — `mobile/.nvmrc`.
- **Workflow** `.github/workflows/mobile-ci.yml`: `paths: ["mobile/**", ".github/workflows/mobile-ci.yml"]` on both push (branch master) and pull_request; `node-version-file: mobile/.nvmrc`; npm cache; jobs cover typecheck + lint + test.
- **4 initial suites** incl. base-url activated.
- **conventions.md "Gap" closed** and replaced by a "Tests — mobile" section.

Deviation, all justified & disclosed in tasks.md:
- `"types": ["jest"]` added to tsconfig (Expo base + `moduleResolution: bundler` did not auto-load `@types/jest`). Reasoned about under Risks — safe.
- `eslint` + `eslint-config-expo` added and two pre-existing lint errors fixed (use-color-scheme.web.ts, plan.tsx). Slightly beyond the literal scope but a legitimate prerequisite: the CI `lint` job could not have been green otherwise. Acceptable.

## Conventions
Consistent with `context/conventions.md` (mobile section):
- Native deps mocked with `jest.mock` (`expo-secure-store`, `./storage`, `@/api/*`); `global.fetch` stubbed via `globalThis.fetch`.
- `localStorage` stubbed for the web branch (no DOM env) — `storage.test.ts:18-28`, exactly as the convention now prescribes.
- Path alias `@/*` used across folders (auth/context.test.tsx), relative `./storage` within `src/api/`.
- No `any` in production changes. Test files use `as jest.Mock` / `as unknown as typeof fetch` casts — idiomatic and not `any`.
- Production files touched (`base-url.ts`, `use-color-scheme.web.ts`, `plan.tsx`) keep named exports (except the route file `plan.tsx`, which correctly default-exports its screen per the expo-router exception).
- No dead code or stray leftovers. `jest.setup.js` warning filter is scoped to one exact message and passes every other `console.warn` through.

## Decisions
No live decision contradicted; the tests actively encode them.
- **navigation-gate-fail-open**: `context.test.tsx:76-86` asserts `hasProfile` stays `null` when the profile check errors ("fail-open"), which matches `context.tsx:26-32` and the decision verbatim (only a confirmed `false` forces onboarding). Correctly aligned, not contradicted.
- **api-base-hosturi-over-platform**: `base-url.ts` resolver unchanged in behavior; the only edit is removing a now-redundant `eslint-disable-next-line no-console`. No conflict.

## Risks
- **(a) `"types": ["jest"]` dropping ambient types** — Reasoned and cleared. The Expo base tsconfig sets no `types`, so previously all `@types/*` were auto-included; now only `jest` is. React/RN/Expo types are pulled through the import graph and the `jsx: react-jsx` runtime, not global ambient inclusion, so they survive. `@types/node` is no longer global, but typecheck passes on `base-url.ts` (`process.env`), so RN/Expo supply those types. Verified empirically: `tsc --noEmit` is green across all `.tsx`. Low residual risk.
- **(b) use-color-scheme.web.ts rewrite** — Behavior preserved. `useSyncExternalStore(emptySubscribe, () => true, () => false)` returns the server snapshot `false` before hydration → returns `'light'`, then client snapshot `true` → returns the real scheme. Same pre-hydration `'light'` guarantee as the old `hasHydrated` state, without a setState-in-effect. Correct.
- **(c) eslint-disable in plan.tsx** — Justified. `setState-in-effect` is disabled on the `useEffect(() => { load(); })` line; every `setState` inside `load` runs after an `await`, past the async boundary the lint rule cannot see. The comment explains this. `setLoading(true)` was removed from `load` (it was redundant — initial state is already `loading=true`, and it's the only caller path on mount). Sound.
- **(d) `npm ci` lockfile sync** — Confirmed in sync (task 10 ran `npm ci --dry-run`; `test:ci` ran here off the installed tree without lockfile complaints). Workflow uses `cache-dependency-path: mobile/package-lock.json` correctly.
- Path scoping: `paths:` on both triggers isolates `mobile/**` from `backend/**`; a backend-only PR will not run this workflow, satisfying the "viceversa" criterion.

## Blockers
None.

## Suggestions
- Non-blocking: consider narrowing `"types": ["jest", "node"]` if `process.env` typing ever regresses under future TS/Expo upgrades — currently fine, so no action needed now.
- Non-blocking: the two CI jobs (`check`, `test`) each run `npm ci` independently. Fine for correctness; a shared install/cache or a single job would shave CI minutes if desired later.

## Verdict
✓ Ready for /nova-wrap
