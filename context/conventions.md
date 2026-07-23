# Conventions

## Code style — backend
- RuboCop `rails-omakase` + `rubocop-rspec` (backend/.rubocop.yml)
- All identifiers in English: classes, models, tables, columns, methods, variables
- Code comments always in English, including config and locale files
- API routes and JSON in English (`/profiles`, `subscription`, `days_per_week`)

## Code style — mobile
- TypeScript `strict: true`; single quotes; 2-space indent
- Path alias `@/*` → `mobile/src/*` — use it for cross-folder imports; relative
  paths only within the same folder (`./storage` inside `src/api/`)
- **Named exports only** — no default exports, except expo-router route files,
  which must default-export their screen
- Function components with an explicit local `type Props = { … }`
- `StyleSheet.create` at the bottom of the file; no inline style objects except
  for dynamic values (`pressed && { opacity: 0.75 }`)
- Colors come from `@/constants/theme` (`Brand.*`), never hardcoded hex in components

## Patterns we follow — backend
- Thin controllers; **service objects** for use cases (`app/services/`)
- **Pure POROs for the domain** — the rules engine (`app/domain/rules/`) has zero
  Rails dependencies and is testable in isolation
- Query objects for complex reads (`app/queries/`); serializers for API output
- **Small files, one responsibility.** Current ceiling in `app/` is ~83 lines; the
  check-in engine is one PORO per rule (`checkin_rules/rule_r1.rb` … `rule_r10.rb`).
  If a file outgrows its single job, split it.
- **SOLID with restraint** — an abstraction when there is a real reason, never
  preventively
- Design patterns where they earn their place (builder, strategy, policy) — the
  plan builders and check-in rules already follow this shape
- User-facing text **always via i18n** (`I18n.t`, `config/locales/*.yml`), never
  hardcoded. Default locale `es`, gem messages (devise) included.

## Patterns we follow — mobile
- **Layered API access**: `src/api/client.ts` owns fetch, JSON headers, bearer token
  and error mapping; one module per resource (`auth.ts`, `plans.ts`) exposing typed
  functions. Screens never call `fetch` directly.
- Platform branching isolated in small wrappers (`api/storage.ts` handles
  SecureStore-vs-localStorage) so the rest of the app never branches on `Platform.OS`
- Shared state via React Context + a guard hook that throws outside its provider
  (`useAuth`); values memoized with `useMemo`, callbacks with `useCallback`
- File-based routing with expo-router; grouped routes (`(app)/`) for authed screens
- Reusable primitives in `src/components/ui/`, themed wrappers in `src/components/`
- Errors as a typed `ApiError` carrying the HTTP status

## Patterns we avoid
- No business logic in controllers or model callbacks
- No Rails coupling inside `app/domain/` (no ActiveRecord, no `Rails.` calls)
- No hardcoded user-facing strings
- No preventive abstraction / SOLID for its own sake
- Mobile: no `any`, no default exports, no `fetch` outside `src/api/`

## Tests — backend
- **RSpec is mandatory for all backend product code.** A feature without tests is
  not considered done.
- The rules engine is covered exhaustively (`spec/domain/`)
- Every fixed bug adds its regression test
- FactoryBot for fixtures, shoulda-matchers for model specs, SimpleCov for coverage
- Layout mirrors `app/`: `spec/domain/`, `spec/models/`, `spec/requests/`, `spec/system/`
- CI green to merge: RuboCop + Brakeman + bundler-audit + RSpec

## Tests — mobile
- **jest-expo** (preset matched to the SDK) + **@testing-library/react-native**.
  Config and scripts in `mobile/package.json`: `test`, `test:ci`, `typecheck`, `lint`.
- Tests live next to the code as `*.test.ts(x)`. Native deps (SecureStore, fetch)
  are mocked with `jest.mock`; no DOM env — stub `localStorage` where the web
  branch needs it.
- Node pinned via `mobile/.nvmrc` (22), used in dev and CI.
- CI green to merge: `mobile-ci.yml` runs typecheck + lint + jest, scoped to
  `mobile/**`. A feature without tests is not considered done here either.
