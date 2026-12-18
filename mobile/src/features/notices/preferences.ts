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

// Label of a notice kind; an unknown kind shows its raw name.
export function kindLabel(kind: string): string {
  const key = KIND_LABELS[kind];
  return key ? t(key) : kind;
}
