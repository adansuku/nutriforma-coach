import { t, type Key } from '@/i18n';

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
