# Review: NUTRI-054

Scope: `git diff master...HEAD`. Static review; the full test suite was not run (another agent was adding specs). Those uncommitted specs are not reviewed.

## Pre-review checks
- `review-checks.sh NUTRI-054 master`: exit 0. Diff non-empty. The "Files to touch" check was skipped (its awk fails on macOS and `tasks.md` has no such section). No root lint/test scripts.

## Spec compliance
- [✓] `session_feedbacks`, PUT/DELETE endpoints, ownership (404 for another user's session), 422 cases.
- [✓] `allow_substitutions`: copied on apply / copy / duplicate / save-as-block / undo snapshot; lock enforced in `ApplySubstitution` with nothing written.
- [✓] Athlete payloads (`skipped`, `feedback`, `prescription`, `kcal`) match `mobile/src/api`.
- [✓] Client file "recent sessions": active link only, inside the existing overview authorization.
- [✗] "Session edit page shows the client's feedback in full": no UI path to it for **done** sessions (suggestion 2).

## Conventions
- `PrescriptionSerializer` depends on a view helper module (`Backoffice::Panel::BlocksHelper`) for duration units. Minor layering smell.
- Texts go through i18n on both sides.

## Decisions
- No conflicts.

## Risks
- No N+1 found: feedbacks and sport metrics are loaded in one query per response.
- No cross-user or cross-organization leak found: athlete writes are scoped by plan owner; coach reads go through the scoped client link.

## Blockers
- None.

## Suggestions
1. **Skip draft can erase a saved comment** — `mobile/src/app/(app)/training/[id].tsx`, skip `TextButton` `onPress`. The draft is reused whenever `value.sessionId === session.id`, even after cancel. Sequence: open skip (empty), cancel, mark done, save comment "X", unmark, "No la he hecho", confirm → sends `comment: null` and X is lost. The reverse also happens: after skip + undo (server deletes the comment), reopening shows the old text and re-sends it. Re-seed the draft from `session.feedback?.comment` on open, or clear it on cancel / confirm / save.
2. **Coach cannot open the feedback of a done session from the calendar** — `client_calendars/_session.html.erb:35` renders the edit link only when `!item.completed`. A done session shows just RPE and a comment icon; the full comment is only in the client file, and only for 14 days.
3. **Saving the rating turns an auto completion into a manual one** — `save_session_feedback.rb` (`complete!`) → `ToggleCompletion#claim_auto_session!`. Finish all exercises, save RPE, then uncheck one exercise: the session stays done (before rating it reopened) and keeps the RPE. Consider not claiming the completion from the feedback path.
4. **A skipped session moved by the coach stays skipped** — `Calendar::MoveItem` keeps the id, so a rescheduled session appears as "No la has hecho" on its new date. Consider resetting `skipped` when the date changes.
5. **Footer can stay hidden on native** (plausible, not reproduced) — `[id].tsx`: it is hidden while `commentFocused`, which only resets on blur. Android keyboard dismiss with back does not blur, and saving the rating keeps the field focused.
6. **Comments reach the request logs** — `filter_parameter_logging.rb` does not filter `comment`, free text that may hold health details.

## Pending outside this review
- `tasks.md`: test audit + full gates and docs (schema, API contract, manual + screenshots) are still unchecked.

## Verdict
✓ Ready for /nova-wrap (no blockers; 1-3 are worth fixing first)
