import { t, type Key } from '@/i18n';
import { MONTH_KEYS, parseIsoDate } from '@/features/hoy/hoy';

const EVENTS: Record<string, Key> = {
  '5k': 'goal.event.fiveK',
  '10k': 'goal.event.tenK',
  half_marathon: 'goal.event.halfMarathon',
  marathon: 'goal.event.marathon',
  competition: 'goal.event.competition',
};

// Uncatalogued sports stay as the backend sends them (PhaseDurations fails open).
export function goalEventLabel(eventType: string): string {
  const key = EVENTS[eventType];

  return key ? t(key) : eventType;
}

const PHASES: Record<string, Key> = {
  base: 'goal.phase.base',
  build: 'goal.phase.build',
  peak: 'goal.phase.peak',
  taper: 'goal.phase.taper',
};

export function goalPhaseLabel(phase: string): string {
  const key = PHASES[phase];

  return key ? t(key) : phase;
}

/** «8 de diciembre» for an ISO date (YYYY-MM-DD…): words, no abbreviations. */
export function dayMonth(iso: string): string {
  const date = parseIsoDate(iso);

  return t('progress.dayMonth', { day: date.getDate(), month: t(MONTH_KEYS[date.getMonth()]) });
}
