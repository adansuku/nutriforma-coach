# expo-router typed routes fail `tsc` until Metro regenerates them

Adding a new screen file (e.g. `src/app/onboarding.tsx`) makes `tsc --noEmit`
report errors like `Type '"/onboarding"' is not assignable to ...` on any
`Redirect`/`router.push` to that route.

Cause: expo-router's typed-routes definitions are code-generated and only
refresh when the Metro dev server (re)starts — not on a standalone `tsc` run.

Fix: run `npx expo start` (bundle once), then `tsc --noEmit` passes. Not a
real type error — don't "fix" it by widening the route types.
