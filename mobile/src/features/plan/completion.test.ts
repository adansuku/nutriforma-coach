import type { NutritionPlan, TrainingPlan } from '@/api/plans';
import {
  isDone,
  pendingExercises,
  withDayIntake,
  withExerciseState,
  withMealState,
  withSessionState,
} from './completion';

const exercise = (id: string, completed?: boolean) => ({
  session_exercise_id: id,
  exercise: { id: `e-${id}`, name: id, muscle_group: null, equipment: null, type: null, image_url: null },
  sets: 3,
  reps: '10',
  rpe: null,
  rest_seconds: null,
  ...(completed === undefined ? {} : { completed, completed_at: null }),
});

const training: TrainingPlan = {
  id: 't1',
  starts_on: '2026-12-14',
  week: 1,
  status: 'active',
  sessions: [
    { id: 's1', day: 1, type: 'strength', duration_minutes: 45, exercises: [exercise('a', true), exercise('b')] },
    { id: 's2', day: 3, type: 'strength', duration_minutes: 45, exercises: [exercise('c', false)] },
  ],
};

const meal = (id: string, day: number) => ({
  id,
  day,
  type: 'lunch',
  recipe: { id: `r-${id}`, name: id, kcal: 500, protein: 30, carbs: 50, fat: 15, tags: [], image_url: null },
});

const nutrition: NutritionPlan = {
  id: 'n1',
  starts_on: '2026-12-14',
  week: 1,
  target_kcal: 2_350,
  protein: 150,
  carbs: 240,
  fat: 70,
  meals: [meal('m1', 1), meal('m2', 2)],
};

const target = { kcal: 2_350, protein: 150, carbs: 240, fat: 70 };

describe('completion helpers', () => {
  it('reads a missing flag as not done', () => {
    expect(isDone({ completed: true })).toBe(true);
    expect(isDone({})).toBe(false);
    expect(isDone(null)).toBe(false);
  });

  it('lists the pending exercises in order', () => {
    expect(pendingExercises(training.sessions[0].exercises).map((item) => item.session_exercise_id)).toEqual(['b']);
  });

  it('updates one exercise without mutating the plan', () => {
    const next = withExerciseState(training, 'b', { completed: true, completed_at: 'now' });

    expect(next.sessions[0].exercises[1]).toMatchObject({ completed: true, completed_at: 'now' });
    expect(next.sessions[1]).toBe(training.sessions[1]);
    expect(training.sessions[0].exercises[1].completed).toBeUndefined();
  });

  it('updates the session state', () => {
    const next = withSessionState(training, 's2', { completed: true, completed_at: 'now' });

    expect(next.sessions[1]).toMatchObject({ completed: true, completed_at: 'now' });
    expect(next.sessions[0]).toBe(training.sessions[0]);
  });

  it('updates a meal and replaces or adds the day intake', () => {
    const marked = withMealState(nutrition, 'm1', { completed: true, completed_at: 'now' });
    expect(marked.meals[0]).toMatchObject({ completed: true });
    expect(marked.meals[1]).toBe(nutrition.meals[1]);

    const day2 = { day: 2, consumed: { kcal: 0, protein: 0, carbs: 0, fat: 0 }, target };
    const day1 = { day: 1, consumed: { kcal: 500, protein: 30, carbs: 50, fat: 15 }, target };
    const added = withDayIntake(withDayIntake(marked, day2), day1);
    expect(added.intake_by_day?.map((entry) => entry.day)).toEqual([1, 2]);

    const replaced = withDayIntake(added, { ...day1, consumed: { ...day1.consumed, kcal: 0 } });
    expect(replaced.intake_by_day).toHaveLength(2);
    expect(replaced.intake_by_day?.[0].consumed.kcal).toBe(0);
  });
});

describe('skipped state and feedback (NUTRI-054)', () => {
  const planWith = (session: object) =>
    ({ id: 't1', sessions: [{ id: 's1', exercises: [], ...session }] }) as unknown as TrainingPlan;

  it('clears skipped when the session is done', () => {
    const next = withSessionState(planWith({ skipped: true }), 's1', { completed: true, completed_at: null });

    expect(next.sessions[0].skipped).toBe(false);
  });

  it('keeps the comment and clears the rpe when unmarked', () => {
    const next = withSessionState(planWith({ completed: true, feedback: { rpe: 8, comment: 'Bien' } }), 's1', {
      completed: false,
      completed_at: null,
    });

    expect(next.sessions[0].feedback).toEqual({ rpe: null, comment: 'Bien' });
  });
});
