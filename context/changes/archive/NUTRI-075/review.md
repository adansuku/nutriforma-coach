# Review: NUTRI-075

## Pre-review checks
`bash novaspec/guardrails/review-checks.sh NUTRI-075 master` → exit 0.

```
✓ Diff is non-empty.
awk: syntax error at source line 5   (BSD awk on macOS: `match(..., m)` is gawk-only)
ℹ︎ tasks.md has no 'Files to touch' section — skipping declared-files check.
ℹ︎ No lint script — skipping.
ℹ︎ No test script — skipping.
```

The declared-files check was skipped because of the awk incompatibility, so it was done by hand.
Every path in `## Files to touch` is in the diff except `backend/app/serializers/invitation_serializer.rb`.
That file needs no change: it already emits `invited_by_id`, which can now be `null`, and
`docs/03-api/contrato-api.md` documents that.

Gates run in the dev container:
- RSpec: **2987 examples, 0 failures** (line coverage 98.72 %).
- RuboCop: 614 files, **no offenses**.
- Brakeman (`bundle exec brakeman`, the same command as CI): **0 warnings, 0 errors**. `bin/brakeman` exits 5 only because of `--ensure-latest` (8.0.5 vs 8.1.1). That is an environment issue that predates this change, and CI doesn't use it.

## Spec compliance
- [✓] Enter `POST /admin/organizations/:id/support` (staff) and exit `DELETE /admin/panel/support`: `Backoffice::SupportSessionsController#create` and `Backoffice::Panel::SupportSessionsController#destroy`, with routes in `config/routes.rb`.
- [✓] Support mode lives in the Admin's session (`session[:support_organization_id]`) and applies only with an authenticated `Admin` and no coach (`SupportMode#support_mode?`).
- [✓] `SupportActor` is a `Data.define(:admin, :organization)` with `id` nil, `support?` true, `role_in` and `organization_roles` (owner only in that organization). `User` has the same interface, and `OrganizationScopedPolicy` and `CoachClientPolicy::Scope` call it. No membership or `User` row is created.
- [✓] Null author plus audit. `panel_author` is nil in support mode and every create, duplicate, scale or invite goes through it. `invitations.invited_by_id` is now nullable through a reversible migration that touches no data. `CoachClient` skips the inviter presence check through `invited_by_staff`.
- [✓] `support_events` table is additive and has the agreed columns, a check constraint on `action` and an index `(organization_id, created_at)`.
- [✓] Support bar is fixed (sticky) on every panel screen, also on mobile (short text below `sm`), with «Salir».
- [✓] Organization detail has «Abrir panel» and the last 20 events (`SUPPORT_EVENTS_LIMIT`). The list has «Abrir panel» per row in its own cell.
- [✓] Closed decisions are respected:
  - favorites and the «Míos» filter are hidden, and the favorite endpoint answers 403;
  - the organization switcher is hidden, and `PATCH /admin/panel/organization` goes home with no change and no event;
  - inviting a client shows a coach selector that defaults to the oldest owner, and `InviteClient` takes `invited_by: nil` plus `inviter_role:`;
  - `after_action` audits non-GET responses < 400, maps action names to events as agreed, and skips `nutrition_preview`;
  - `enter`, `exit` on switching organization, `exit` on exit and on sign-out;
  - signing in as a coach cleans the key.
- [✓] Edge and failure cases:
  - a deleted organization cleans the key and returns to `/admin` with an i18n alert;
  - a coach who calls `POST …/support` is sent back to their own panel by `Backoffice::BaseController#require_admin!`;
  - a resource of another organization is a 404, because scope still runs first;
  - a 422 writes no event;
  - a refused delete (item in use) writes no event (`skip_support_audit!`).
- [✓] Every panel screen is covered by a request spec in support mode (`support_mode_spec.rb:157-164, 206-209`, plus `support_mode_boundaries_spec.rb`). This covers the risk the proposal names.
- [✓] Docs: staff manual chapter `docs/manual/staff/modo-soporte.md` with regenerated screenshots, `vision.md`, `esquema-bd.md`, `contrato-api.md`, `context/services/backend.md`, and the new decision `staff-support-mode-actor.md`.

## Conventions
- Code and comments are in English. All user-visible text goes through i18n (`config/locales/support.{es,en}.yml`), including the bar, flashes, the event list, the coach selector and the «Staff de Nutriforma» fallback for invitations with no inviter.
- Thin controllers. The shared logic sits in two concerns (`Backoffice::SupportSession`, `Backoffice::Panel::SupportMode`), and the actor is a PORO. This matches the repo's patterns.
- Migrations are additive and reversible. `schema.rb` matches.
- Microanimations respect `prefers-reduced-motion` (`application.css`, reduced-motion block covers the bar, the events, the buttons and the select).
- No dead code or stray debug output found.

## Decisions
- `staff-support-mode-actor.md` (new) is implemented as written.
- `permission-matrix-single-poro.md`: the matrix is unchanged, and the policies only resolve the role through `role_in` / `organization_roles`. No conflict.
- `pundit-scope-first-then-authorize.md`: scope still comes before authorize, so another organization's record is a 404, as the specs show. No conflict.
- `coach-web-session-warden-scope.md`: the coach is still read with `warden.user(:coach)`. Support mode adds no Devise mapping and the Admin scope is the existing one. Sign-in and sign-out still clear both scopes and now also clear the support key. No conflict.

## Risks
- **Admin deletion:** `support_events.admin_id` uses the default `RESTRICT` foreign key (`db/migrate/20261217180000_create_support_events.rb:13`, intended "to keep who did it"). `Admin` has no `has_many :support_events, dependent: :restrict_with_error`, so destroying an admin who has events would raise `PG::ForeignKeyViolation`, a 500 instead of a validation error. No UI deletes admins today (and there is no Avo resource), so this does not block.
- **Rollback of `AllowNullInvitationsInvitedBy`:** once the staff has created an invitation in support mode, `db:rollback` of `20261217180100` fails on rows with a null `invited_by_id`. The tasks.md rollback plan says "no data to lose except events", which is incomplete. This is documentation only.
- **Audit write in `after_action`** (`support_mode.rb:82-87`): `SupportEvent.create!` runs after the action's write has committed. If it raised, the user would see a 500 although the change was saved. This is very unlikely: the attributes are controlled and an invalid uuid casts to nil.
- **Screenshots write to the dev DB:** `tools/screenshots/screens.json` (staff-modo-soporte*) adds `enter`/`exit` rows to the demo organization's `support_events` on every regeneration. The entry's description says so, but it adds up over time in the development database (see CLAUDE.md, manual test data).

## Blockers
- None.

## Suggestions
- `backend/app/models/support_actor.rb:11`: the comment points to `AUTOPILOT.md`, which is excluded from the repo (`.git/info/exclude`). Point it to `context/decisions/staff-support-mode-actor.md` instead.
- `backend/app/models/admin.rb`: add `has_many :support_events, dependent: :restrict_with_error` so the FK restriction becomes a readable error.
- `backend/app/views/backoffice/organizations/_support_event.html.erb:5`: the `default: event.resource_type.titleize` fallback shows an English class name if a new resource is audited without a translation. Acceptable as a fallback, but add a key for each new audited resource.
- `novaspec/guardrails/review-checks.sh`: the `match(..., m)` call needs gawk, so on macOS the declared-files check is skipped silently. This is outside the ticket's scope and belongs to the framework.

## Verdict
✓ Ready for /nova-wrap
