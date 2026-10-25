import { t, type Key } from '@/i18n';

const EVENTS: Record<string, Key> = {
  '5k': 'goal.event.fiveK',
  '10k': 'goal.event.tenK',
  half_marathon: 'goal.event.halfMarathon',
  marathon: 'goal.event.marathon',
};

// Uncatalogued sports stay as the backend sends them (PhaseDurations fails open).
export function goalEventLabel(eventType: string): string {
  const key = EVENTS[eventType];

  return key ? t(key) : eventType;
}
