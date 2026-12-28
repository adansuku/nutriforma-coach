import type { Href } from 'expo-router';
import type { Notice } from '@/api/notices';
import { MONTH_KEYS } from '@/features/hoy/hoy';
import { t } from '@/i18n';

type IconName = 'sparkles-outline' | 'medkit-outline' | 'checkmark-done-outline' | 'hourglass-outline' | 'chatbubble-ellipses-outline' | 'create-outline' | 'clipboard-outline' | 'chatbubble-outline' | 'notifications-outline' | 'mail-unread-outline';

function num(value: unknown): number | null {
  return typeof value === 'number' && Number.isFinite(value) ? value : null;
}

function str(value: unknown): string | null {
  return typeof value === 'string' && value.trim() !== '' ? value.trim() : null;
}

// Signed percentage in words: «+5 %», «-8 %». Zero and null mean "no change".
function percent(value: number | null): string | null {
  if (value === null) return null;
  const rounded = Math.round(value);
  if (rounded === 0) return null;
  return `${rounded > 0 ? '+' : '-'}${Math.abs(rounded)} %`;
}

// delta_kcal is already a percentage; delta_volume is a fraction (-0.25).
export function deltaLabels(payload: Notice['payload']): { kcal: string | null; volume: string | null } {
  const volume = num(payload.delta_volume);
  return {
    kcal: percent(num(payload.delta_kcal)),
    volume: percent(volume === null ? null : volume * 100),
  };
}

export type NoticeText = { title: string; body: string };

// Kind + payload -> text. Unknown kinds fall back to a generic row.
export function noticeText(notice: Notice): NoticeText {
  const p = notice.payload ?? {};
  const week = num(p.week);

  switch (notice.kind) {
    case 'plan_generated':
      return {
        title: t('notices.plan_generated.title'),
        body: week !== null ? t('notices.plan_generated.body', { week }) : t('notices.plan_generated.bodyNoWeek'),
      };
    case 'plan_adjusted_injury':
      return { title: t('notices.plan_adjusted_injury.title'), body: t('notices.plan_adjusted_injury.body') };
    case 'checkin_processed':
    case 'checkin_reviewed': {
      const { kcal, volume } = deltaLabels(p);
      const comment = notice.kind === 'checkin_reviewed' ? str(p.comment) : null;
      const title = t(notice.kind === 'checkin_reviewed' ? 'notices.checkin_reviewed.title' : 'notices.checkin_processed.title');
      if (comment) return { title, body: t('notices.checkin_reviewed.bodyComment', { comment }) };
      if (kcal && volume) return { title, body: t('notices.checkin_processed.bodyAdjusted', { kcal, volume }) };
      if (kcal) return { title, body: t('notices.checkin_processed.bodyKcal', { kcal }) };
      if (volume) return { title, body: t('notices.checkin_processed.bodyVolume', { volume }) };
      return {
        title,
        body: t(notice.kind === 'checkin_reviewed' ? 'notices.checkin_reviewed.body' : 'notices.checkin_processed.body'),
      };
    }
    case 'checkin_in_review':
      return { title: t('notices.checkin_in_review.title'), body: t('notices.checkin_in_review.body') };
    case 'checkin_pending':
      return {
        title: t('notices.checkin_pending.title'),
        body: week !== null ? t('notices.checkin_pending.body', { week }) : t('notices.checkin_pending.bodyNoWeek'),
      };
    case 'plan_assigned':
      return { title: t('notices.plan_assigned.title'), body: t('notices.plan_assigned.body') };
    case 'plan_updated':
      return { title: t('notices.plan_updated.title'), body: t('notices.plan_updated.body') };
    case 'coach_comment': {
      const comment = str(p.comment);
      return {
        title: t('notices.coach_comment.title'),
        body: comment ? t('notices.coach_comment.bodyComment', { comment }) : t('notices.coach_comment.body'),
      };
    }
    case 'message_new':
      return { title: t('notices.message_new.title'), body: t('notices.message_new.body') };
    default:
      return { title: t('notices.generic.title'), body: t('notices.generic.body') };
  }
}

export function noticeIcon(kind: string): IconName {
  switch (kind) {
    case 'plan_generated': return 'sparkles-outline';
    case 'plan_adjusted_injury': return 'medkit-outline';
    case 'checkin_processed': return 'checkmark-done-outline';
    case 'checkin_in_review': return 'hourglass-outline';
    case 'checkin_reviewed': return 'chatbubble-ellipses-outline';
    case 'checkin_pending': return 'create-outline';
    case 'plan_assigned':
    case 'plan_updated': return 'clipboard-outline';
    case 'coach_comment': return 'chatbubble-outline';
    case 'message_new': return 'mail-unread-outline';
    default: return 'notifications-outline';
  }
}

// Where tapping a notice leads; null for unknown kinds (it only gets marked read).
export function noticeRoute(notice: Notice): Href | null {
  switch (notice.kind) {
    case 'plan_generated':
    case 'plan_adjusted_injury':
    case 'plan_assigned':
    case 'plan_updated':
      return '/(app)/plan';
    case 'checkin_processed':
      // With an adjustment, the evolution is the most useful place to look.
      return str(notice.payload?.adjustment_id) ? '/(app)/progress' : '/(app)/checkin';
    case 'checkin_reviewed':
    case 'checkin_in_review':
    case 'checkin_pending':
    // The coach's comment is shown with the review, in Check-in (NUTRI-111).
    case 'coach_comment':
      return '/(app)/checkin';
    case 'message_new':
      return '/(app)/messages';
    default:
      return null;
  }
}

// Relative date in words, falling back to the full date after a month.
export function relativeDate(iso: string, now: Date = new Date()): string {
  const then = new Date(iso);
  const minutes = Math.floor((now.getTime() - then.getTime()) / 60000);
  if (Number.isNaN(minutes) || minutes < 1) return t('notices.justNow');
  if (minutes < 60) return t('notices.minutesAgo', { count: minutes });
  const hours = Math.floor(minutes / 60);
  if (hours < 24) return t('notices.hoursAgo', { count: hours });
  const days = Math.floor(hours / 24);
  if (days === 1) return t('notices.yesterday');
  if (days < 30) return t('notices.daysAgo', { count: days });
  return t('notices.fullDate', { day: then.getDate(), month: t(MONTH_KEYS[then.getMonth()]), year: then.getFullYear() });
}
