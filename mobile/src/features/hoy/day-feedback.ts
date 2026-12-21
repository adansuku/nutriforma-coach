import type { PlannedMeal, TrainingSession } from '@/api/plans';
import { isDone } from '@/features/plan/completion';

// Feedback of Hoy after marking things done in the details (NUTRI-113, B15,
// T3). Hoy has no checks of its own: it refetches on focus, so it compares
// what was done on its last view of the day with what is done now.

/** What Hoy last showed of the day: its identity, the done items, the streak. */
export type DaySnapshot = {
  /** Plans + plan days shown; another key is another day, never "newly done". */
  key: string;
  /** Ids (`session:…`, `meal:…`) of every item of the day. */
  items: string[];
  /** The subset of `items` already done. */
  done: string[];
  streak: number;
};

export type DayFeedback = {
  /** Items that turned done since the last view: their check pops. */
  newlyDone: string[];
  /** Every item of the day is done now and was not before: «¡Día completado!». */
  dayCompleted: boolean;
  /** The streak grew since the last view: its count pops. */
  streakGrew: boolean;
};

export const NO_FEEDBACK: DayFeedback = { newlyDone: [], dayCompleted: false, streakGrew: false };

export const sessionItemId = (session: Pick<TrainingSession, 'id'>) => `session:${session.id}`;
export const mealItemId = (meal: Pick<PlannedMeal, 'id'>) => `meal:${meal.id}`;

type DayInput = {
  trainingId: string | null | undefined;
  trainingDay: number | null;
  sessions: TrainingSession[];
  nutritionId: string | null | undefined;
  nutritionDay: number | null;
  meals: PlannedMeal[];
  streak: number | undefined;
};

/** The day Hoy is showing, reduced to what the feedback compares. */
export function snapshotDay(input: DayInput): DaySnapshot {
  const entries = [
    ...input.sessions.map((session) => ({ id: sessionItemId(session), done: isDone(session) })),
    ...input.meals.map((meal) => ({ id: mealItemId(meal), done: isDone(meal) })),
  ];

  return {
    key: [input.trainingId ?? '-', input.trainingDay ?? '-', input.nutritionId ?? '-', input.nutritionDay ?? '-'].join(
      '|',
    ),
    items: entries.map((entry) => entry.id),
    done: entries.filter((entry) => entry.done).map((entry) => entry.id),
    streak: input.streak ?? 0,
  };
}

const allDone = (snapshot: DaySnapshot) => snapshot.items.length > 0 && snapshot.done.length === snapshot.items.length;

/**
 * What changed between the last view and this one. The first view (no
 * `previous`) and a different day or plan give no feedback: nothing was
 * marked "just now" there.
 */
export function diffDay(previous: DaySnapshot | null, current: DaySnapshot): DayFeedback {
  if (!previous || previous.key !== current.key) return NO_FEEDBACK;

  const before = new Set(previous.done);
  const newlyDone = current.done.filter((id) => !before.has(id));

  return {
    newlyDone,
    dayCompleted: newlyDone.length > 0 && allDone(current) && !allDone(previous),
    streakGrew: current.streak > previous.streak,
  };
}
