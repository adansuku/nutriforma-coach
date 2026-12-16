import type { NutritionPlan, TrainingPlan } from '@/api/plans';
import {
  formatNumber,
  intakeForDay,
  longDate,
  mealLabel,
  mealsForToday,
  needsCheckin,
  planDayIndex,
  plannedKcal,
  sessionForToday,
  sessionLabel,
  workoutMeta,
} from './hoy';

const trainingPlan: TrainingPlan = {
  id: 't1',
  starts_on: '2026-10-19',
  week: 1,
  status: 'active',
  sessions: [
    {
      id: 's1',
      day: 1,
      type: 'strength',
      duration_minutes: 45,
      exercises: [],
    },
    {
      id: 's2',
      day: 7,
      type: 'mobility',
      duration_minutes: 20,
      exercises: [],
    },
  ],
};

const meals: NutritionPlan['meals'] = [
  {
    id: 'm3',
    day: 7,
    type: 'dinner',
    recipe: { id: 'r3', name: 'Cena', kcal: 600, protein: 30, carbs: 60, fat: 20, tags: [], image_url: null },
  },
  {
    id: 'm2',
    day: 7,
    type: 'lunch',
    recipe: { id: 'r2', name: 'Comida', kcal: 900, protein: 45, carbs: 90, fat: 30, tags: [], image_url: 'https://x.test/2.jpg' },
  },
  {
    id: 'm1',
    day: 1,
    type: 'breakfast',
    recipe: { id: 'r1', name: 'Desayuno del día 1', kcal: 500, protein: 20, carbs: 55, fat: 18, tags: [], image_url: null },
  },
];

const nutritionPlan: NutritionPlan = {
  id: 'n1',
  starts_on: '2026-10-19',
  week: 1,
  target_kcal: 2_340,
  protein: 150,
  carbs: 240,
  fat: 70,
  meals,
};

const sunday = new Date(2026, 9, 25); // 2026-10-25

describe('planDayIndex', () => {
  it('starts at day 1 on starts_on', () => {
    expect(planDayIndex('2026-10-19', new Date(2026, 9, 19))).toBe(1);
  });

  it('wraps to day 7 on the seventh day', () => {
    expect(planDayIndex('2026-10-19', sunday)).toBe(7);
  });

  it('starts a new week after seven days', () => {
    expect(planDayIndex('2026-10-19', new Date(2026, 9, 26))).toBe(1);
  });

  it('clamps dates before the start to day 1', () => {
    expect(planDayIndex('2026-10-19', new Date(2026, 9, 10))).toBe(1);
  });
});

describe('sessionForToday', () => {
  it('picks the session of the real day, not the first one', () => {
    expect(sessionForToday(trainingPlan, sunday)?.id).toBe('s2');
  });

  it('returns null on a rest day', () => {
    expect(sessionForToday(trainingPlan, new Date(2026, 9, 21))).toBeNull();
  });

  it('returns null without a plan', () => {
    expect(sessionForToday(null, sunday)).toBeNull();
  });
});

describe('mealsForToday', () => {
  it('filters by day and sorts by meal slot', () => {
    expect(mealsForToday(nutritionPlan, 7).map((meal) => meal.id)).toEqual(['m2', 'm3']);
  });

  it('returns an empty list without a plan', () => {
    expect(mealsForToday(null, 3)).toEqual([]);
  });
});

describe('plannedKcal', () => {
  it('sums the day plan', () => {
    expect(plannedKcal(mealsForToday(nutritionPlan, 7))).toBe(1_500);
  });
});

describe('formatNumber', () => {
  it('separates thousands with a space', () => {
    expect(formatNumber(2_340)).toBe('2 340');
    expect(formatNumber(850)).toBe('850');
    expect(formatNumber(12_000)).toBe('12 000');
  });
});

describe('needsCheckin', () => {
  it('is due when there is no check-in', () => {
    expect(needsCheckin(null, sunday)).toBe(true);
  });

  it('is not due six days after the last one', () => {
    expect(needsCheckin('2026-10-19', sunday)).toBe(false);
  });

  it('is due seven days after the last one', () => {
    expect(needsCheckin('2026-10-18', sunday)).toBe(true);
  });
});

describe('labels and date', () => {
  it('formats a long date in words', () => {
    expect(longDate(new Date(2026, 9, 26))).toBe('lunes 26 de octubre');
  });

  it('translates meal and session types', () => {
    expect(mealLabel('breakfast')).toBe('Desayuno');
    expect(mealLabel('snack')).toBe('Tentempié');
    expect(sessionLabel('strength')).toBe('Fuerza');
    expect(sessionLabel('run')).toBe('Carrera');
    expect(sessionLabel('run_quality')).toBe('Carrera de calidad');
    expect(sessionLabel('unknown')).toBe('Entreno');
  });

  it('builds the workout meta line', () => {
    expect(workoutMeta(42, 6)).toBe('42 min · 6 ejercicios');
    expect(workoutMeta(42, 1)).toBe('42 min · 1 ejercicio');
    expect(workoutMeta(42, 0)).toBe('42 min');
  });
});

describe('intakeForDay', () => {
  const base: NutritionPlan = {
    id: 'n1',
    starts_on: '2026-10-19',
    week: 1,
    target_kcal: 2_350,
    protein: 150,
    carbs: 240,
    fat: 70,
    meals: [],
  };
  const target = { kcal: 2_350, protein: 150, carbs: 240, fat: 70 };

  it('picks the entry of the requested day', () => {
    const plan = {
      ...base,
      intake_by_day: [
        { day: 1, consumed: { kcal: 1_240, protein: 80, carbs: 120, fat: 40 }, target },
        { day: 2, consumed: { kcal: 0, protein: 0, carbs: 0, fat: 0 }, target },
      ],
    };

    expect(intakeForDay(plan, 1)?.consumed.kcal).toBe(1_240);
    expect(intakeForDay(plan, 3)).toBeNull();
  });

  it('is null for older payloads and for no plan', () => {
    expect(intakeForDay(base, 1)).toBeNull();
    expect(intakeForDay(null, 1)).toBeNull();
  });
});
