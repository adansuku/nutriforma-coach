// One-shot "the change is done" message (NUTRI-113, B37). The exercise and
// recipe details go back after a substitution, and `router.back()` carries no
// params, so the detail leaves the message here and the list screen it returns
// to takes it on focus and says so. Taking it clears it: it shows once.

export type ChangeKind = 'exercise' | 'meal';

let pending: ChangeKind | null = null;

/** A substitution of this kind just succeeded in a detail screen. */
export function announceChange(kind: ChangeKind) {
  pending = kind;
}

/** True once if a change of `kind` was announced since the last call. */
export function takeChange(kind: ChangeKind): boolean {
  if (pending !== kind) return false;
  pending = null;
  return true;
}
