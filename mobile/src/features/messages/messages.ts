import type { Href } from 'expo-router';
import * as plansApi from '@/api/plans';
import type { Message, MessageAnchor } from '@/api/messages';
import { MONTH_KEYS } from '@/features/hoy/hoy';
import { t } from '@/i18n';

// Appends `incoming` to `current` skipping ids already present, keeping the
// chronological order the API uses (oldest first).
export function mergeMessages(current: Message[], incoming: Message[]): Message[] {
  if (incoming.length === 0) return current;
  const seen = new Set(current.map((m) => m.id));
  const fresh = incoming.filter((m) => !seen.has(m.id));
  if (fresh.length === 0) return current;
  return [...current, ...fresh].sort((a, b) => (a.created_at < b.created_at ? -1 : a.created_at > b.created_at ? 1 : 0));
}

// Polling cursor: `created_at` of the newest message (µs precision, as sent).
export function cursorOf(messages: Message[]): string | undefined {
  return messages.length > 0 ? messages[messages.length - 1].created_at : undefined;
}

export function anchorLabel(anchor: MessageAnchor): string {
  const kind = t(anchor.type === 'session' ? 'messages.anchorSession' : 'messages.anchorMeal');
  const match = anchor.date?.match(/^(\d{4})-(\d{2})-(\d{2})$/);
  if (!match) return anchor.title ? `${kind} · ${anchor.title}` : kind;
  const month = t(MONTH_KEYS[Number(match[2]) - 1]);
  return `${kind} · ${t('messages.anchorWithDate', { title: anchor.title, day: Number(match[3]), month })}`;
}

export function timeOf(iso: string): string {
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return '';
  return `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`;
}

function sameDay(a: Date, b: Date): boolean {
  return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate();
}

// Heading of a run of messages from the same calendar day.
export function dayHeading(iso: string, now: Date = new Date()): string {
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return '';
  if (sameDay(d, now)) return t('messages.dayToday');
  const yesterday = new Date(now);
  yesterday.setDate(now.getDate() - 1);
  if (sameDay(d, yesterday)) return t('messages.dayYesterday');
  return t('notices.fullDate', { day: d.getDate(), month: t(MONTH_KEYS[d.getMonth()]), year: d.getFullYear() });
}

// The anchor only carries the session/meal id, so the plan that holds it is
// looked up in the latest plans. When it is gone from them (an older week, or
// regenerated) it returns null and the caller falls back to the Hoy tab.
export async function anchorHref(anchor: MessageAnchor): Promise<Href | null> {
  try {
    if (anchor.type === 'session') {
      const plan = await plansApi.latestTrainingPlan();
      if (plan?.sessions.some((s) => s.id === anchor.id)) {
        return { pathname: '/(app)/training/[id]', params: { id: plan.id, sessionId: anchor.id } };
      }
    } else {
      const plan = await plansApi.latestNutritionPlan();
      const meal = plan?.meals.find((m) => m.id === anchor.id);
      if (plan && meal) {
        return { pathname: '/(app)/nutrition/[id]', params: { id: plan.id, day: String(meal.day) } };
      }
    }
  } catch {
    // Treated as "not found": the Hoy tab is still a useful landing.
  }
  return null;
}
