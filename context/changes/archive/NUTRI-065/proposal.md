# NUTRI-065 — Coach demo data

## Decisions (closed by the factory, provisional)
- `bin/rails demo:seed` does not exist yet (NUTRI-030 is pending), so this ticket creates the task
  (`backend/lib/tasks/demo.rake`, logic in `Demo::SeedCoachOrganization`, plain service objects) and
  fills it with the coach organization. NUTRI-030 later adds the solo-athlete account to the same task.
- Idempotent: every demo row is keyed by a fixed `@demo.nutriforma.dev` email / fixed name inside the demo
  organization; the task wipes and rebuilds only the demo organization's own data (never other users).
  Deleting demo rows is allowed because they are the seed's own rows; nothing outside the demo org is touched.
- Blocked in `production` (raises); allowed in development/staging (and test, for the spec).
- Organization "Nutriforma Demo Coaching": owner, coach, assistant; 6 clients (trail, boxing, padel,
  strength, running, hyrox) with 4-6 weeks of history built through the real services (plan generation,
  block application, check-ins → process_checkin, messages, notices), not hand-made rows where a service exists.
- Own library items (recipes/exercises), training and diet blocks, applied programs, pending check-ins
  for review, conversations/messages and notices.
- Accounts documented in `README.dev.md` and the manual (coach chapter); screenshot tool accounts stay as is
  (provisional accounts in `tools/screenshots/accounts.mjs` remain; demo accounts are listed in docs).
- Fixed demo password `demopass123`, documented.
