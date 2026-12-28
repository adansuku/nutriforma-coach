# NUTRI-104 — Backoffice: polish of staff screens and coach panel

Type: fix (backoffice only). No schema, API or mobile changes. Ticket: `tasks/NUTRI-104-*.md`
(the nine numbered defects and acceptance criteria there are the scope).

## Closed decisions
1. No horizontal page scroll at 375 px on any staff screen (organization detail, user detail,
   catalog headers). Wide tables scroll inside their card or stack; no table redesign.
2. One shared backoffice formatting helper (date, date+time, weight) used by staff and panel:
   long Spanish date ("24 de diciembre de 2026"), decimal comma via i18n number formats.
   `panel_date` / `panel_kg` reuse it. The staff support activity log keeps the time.
3. User detail shows the client relationship: active link first (organization → link to
   `/admin/organizations/:id`, coach, status, since when); pending/archived history is not needed
   beyond the current (active) link, with an explicit empty state. Memberships card stays.
4. Tab titles: every backoffice page ends in " · Nutriforma", enforced in the layouts, never doubled.
5. Invite-member error: visible without scrolling after submit (scroll + focus on the message),
   working with and without JavaScript as far as the platform allows.
6. Client invitation copy depends on whether the web link exists (one link vs. several).
7. Settings avatars use the same two initials as the rest of the panel.
8. All texts via i18n (es + en).

## Out of scope
Staff opening a panel (NUTRI-075), redesign of staff tables.

## Success criteria
Ticket acceptance criteria; request/view specs for defects 2, 3 and 7; RSpec, RuboCop, Brakeman green.
