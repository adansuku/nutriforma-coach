import { t, type Key } from '@/i18n';

const KIND_LABELS: Record<string, Key> = {
  plan_generated: 'notifprefs.kind.plan_generated',
  checkin_processed: 'notifprefs.kind.checkin_processed',
  checkin_in_review: 'notifprefs.kind.checkin_in_review',
  checkin_reviewed: 'notifprefs.kind.checkin_reviewed',
  plan_adjusted_injury: 'notifprefs.kind.plan_adjusted_injury',
  checkin_pending: 'notifprefs.kind.checkin_pending',
  plan_assigned: 'notifprefs.kind.plan_assigned',
  plan_updated: 'notifprefs.kind.plan_updated',
  coach_comment: 'notifprefs.kind.coach_comment',
  message_new: 'notifprefs.kind.message_new',
};

// Kinds the API also lists for a user who is a coach (NUTRI-059). The app is
// athlete-only: coaches set these in the /admin panel, so they are hidden here.
const COACH_ONLY_KINDS = new Set([
  'checkin_received',
  'session_completed',
  'session_skipped',
  'injury_reported',
  'client_inactive',
  'invitation_accepted',
  'generation_done',
  'plan_export_ready',
  'daily_digest',
]);

export function isAthleteKind(kind: string): boolean {
  return !COACH_ONLY_KINDS.has(kind);
}

// Label of a notice kind; an unknown kind shows its raw name.
export function kindLabel(kind: string): string {
  const key = KIND_LABELS[kind];
  return key ? t(key) : kind;
}
