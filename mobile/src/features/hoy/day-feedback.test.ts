import type { PlannedMeal, TrainingSession } from '@/api/plans';
import { diffDay, NO_FEEDBACK, snapshotDay } from './day-feedback';

const session = (id: string, completed = false) => ({ id, completed }) as unknown as TrainingSession;
const meal = (id: string, completed = false) => ({ id, completed }) as unknown as PlannedMeal;

const day = (sessions: TrainingSession[], meals: PlannedMeal[], streak = 2, nutritionDay = 3) =>
  snapshotDay({ trainingId: 't1', trainingDay: 3, sessions, nutritionId: 'n1', nutritionDay, meals, streak });

describe('Hoy day feedback', () => {
  it('lists every item of the day and the done ones', () => {
    expect(day([session('s1', true)], [meal('m1'), meal('m2', true)])).toEqual({
      key: 't1|3|n1|3',
      items: ['session:s1', 'meal:m1', 'meal:m2'],
      done: ['session:s1', 'meal:m2'],
      streak: 2,
    });
  });

  it('gives no feedback on the first view', () => {
    expect(diffDay(null, day([session('s1', true)], [meal('m1', true)]))).toBe(NO_FEEDBACK);
  });

  it('gives no feedback for another day or plan', () => {
    const before = day([session('s1')], [meal('m1')]);
    expect(diffDay(before, day([session('s1', true)], [meal('m1', true)], 2, 4))).toBe(NO_FEEDBACK);
  });

  it('reports the items that turned done since the last view', () => {
    const before = day([session('s1')], [meal('m1'), meal('m2')]);
    expect(diffDay(before, day([session('s1')], [meal('m1', true), meal('m2')]))).toEqual({
      newlyDone: ['meal:m1'],
      dayCompleted: false,
      streakGrew: false,
    });
  });

  it('completes the day only when the last pending item turns done', () => {
    const before = day([session('s1', true)], [meal('m1')]);
    const after = day([session('s1', true)], [meal('m1', true)], 3);
    expect(diffDay(before, after)).toEqual({ newlyDone: ['meal:m1'], dayCompleted: true, streakGrew: true });
    // Coming back to an already complete day does not celebrate again.
    expect(diffDay(after, after)).toEqual({ newlyDone: [], dayCompleted: false, streakGrew: false });
  });

  it('never completes an empty day', () => {
    expect(diffDay(day([], []), day([], [])).dayCompleted).toBe(false);
  });

  it('does not count an item marked as pending again', () => {
    const before = day([], [meal('m1', true)]);
    expect(diffDay(before, day([], [meal('m1')])).newlyDone).toEqual([]);
  });
});
