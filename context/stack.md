# Stack

## Language & runtime
- Ruby 3.3.14 (backend/.ruby-version; latest 3.3 patch on GitHub runners)
- TypeScript ~6.0.3 / React 19.2.3 (mobile/package.json)
- Node — version unpinned (no .nvmrc, no `engines` field)

## Framework
- Backend: Rails 8.1.4 (load_defaults 8.1, API mode + ERB admin panel under /admin)
- Mobile: Expo ~57.0.4 / React Native 0.86.0, expo-router (typed routes, React Compiler)

## Key dependencies
- PostgreSQL 16, Redis 7, Sidekiq
- Auth: devise + devise-jwt (mobile API), devise session (admin); pundit for authz
- API: jsonapi-serializer · Payments: stripe · Monitoring: sentry-ruby / sentry-rails
- Admin UI: tailwindcss-rails, turbo-rails, stimulus-rails, importmap-rails
- PDF: prawn 2.4 + prawn-table (no browser; see `decisions/plan-pdf-with-prawn.md`) · Jobs: sidekiq-cron
- Mobile: expo-secure-store (token storage), react-native-reanimated, expo-glass-effect
- i18n: rails-i18n (default locale `es`)

## Infrastructure
- Docker Compose for all local dev — Rails :5002, Postgres :5433, Redis :6381 on host
  (non-standard ports to avoid clashing with other local Rails apps)
- CI: GitHub Actions (.github/workflows/backend-ci.yml) — RuboCop, Brakeman,
  bundler-audit, RSpec against Postgres 16 + Redis 7 service containers.
  Scoped to `backend/**` only; there is no CI for `mobile/`.
- Deploy: Kamal (Docker to VPS); Thruster in front of Puma
