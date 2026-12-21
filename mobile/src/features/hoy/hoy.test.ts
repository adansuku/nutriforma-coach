import type { NutritionPlan, TrainingPlan } from '@/api/plans';
import {
  defaultDay,
  formatNumber,
  formatTime,
  intakeForDay,
  joinList,
  longDate,
  mealHeading,
  mealLabel,
  mealsForDay,
  needsCheckin,
  nextSession,
  parseIsoDate,
  planDays,
  plannedKcal,
  planToday,
  sessionDate,
  sessionForDay,
  sessionImages,
  SESSION_KEYS,
  sessionLabel,
  sessionTitle,
  trainingTitle,
  weekdayInitial,
  weekSessions,
  weekOverview,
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

// Days as the backend sends them (NUTRI-023): plan starts on Monday
// 2026-10-19; day 3 is Wednesday 21; only days 1 and 7 have a session.
const trainingDays = Array.from({ length: 7 }, (_, index) => ({
  day: index + 1,
  date: `2026-10-${19 + index}`,
  rest: index !== 0 && index !== 6,
  session_id: index === 0 ? 's1' : index === 6 ? 's2' : null,
}));

describe('planToday', () => {
  it('reads today_day from the backend', () => {
    expect(planToday({ ...trainingPlan, today_day: 3, period: 'current' })).toBe(3);
  });

  it('is null outside the plan week', () => {
    expect(planToday({ ...trainingPlan, today_day: null, period: 'finished' })).toBeNull();
    expect(planToday(null)).toBeNull();
  });

  it('reads an older payload without today_day as day 1', () => {
    expect(planToday(trainingPlan)).toBe(1);
  });
});

describe('weekOverview', () => {
  const current = { ...trainingPlan, today_day: 3, period: 'current' as const };
  const finished = { ...nutritionPlan, today_day: null, period: 'finished' as const };
  const upcoming = { ...nutritionPlan, starts_on: '2026-10-26', today_day: null, period: 'upcoming' as const };

  it('is current when any plan is in its week', () => {
    expect(weekOverview([current, finished])).toEqual({ period: 'current' });
  });

  it('is finished only when every plan is past', () => {
    expect(weekOverview([{ ...trainingPlan, today_day: null, period: 'finished' }, finished])).toEqual({
      period: 'finished',
    });
  });

  it('is upcoming with the earliest start when a plan is still to come', () => {
    expect(
      weekOverview([{ ...trainingPlan, starts_on: '2026-10-28', today_day: null, period: 'upcoming' }, upcoming]),
    ).toEqual({ period: 'upcoming', startsOn: '2026-10-26' });
  });

  it('counts older payloads as the current week', () => {
    expect(weekOverview([trainingPlan, null])).toEqual({ period: 'current' });
  });
});

describe('sessionForDay', () => {
  const plan: TrainingPlan = { ...trainingPlan, days: trainingDays, today_day: 3, period: 'current' };

  it('picks the session the backend assigns to the day', () => {
    expect(sessionForDay(plan, 7)?.id).toBe('s2');
    expect(sessionForDay(plan, 1)?.id).toBe('s1');
  });

  it('returns null on an explicit rest day (Wednesday, day 3)', () => {
    expect(sessionForDay(plan, 3)).toBeNull();
  });

  it('falls back to the session number without days', () => {
    expect(sessionForDay(trainingPlan, 7)?.id).toBe('s2');
    expect(sessionForDay(trainingPlan, 2)).toBeNull();
  });

  it('returns null without a plan or outside the week', () => {
    expect(sessionForDay(null, 1)).toBeNull();
    expect(sessionForDay(plan, null)).toBeNull();
  });
});

describe('mealsForDay', () => {
  it('filters by day and sorts by slot when there is no time', () => {
    expect(mealsForDay(nutritionPlan, 7).map((meal) => meal.id)).toEqual(['m2', 'm3']);
  });

  it('sorts by time of day when the backend sends it', () => {
    const timed: NutritionPlan = {
      ...nutritionPlan,
      meals: [
        { ...meals[0], id: 'late-dinner', type: 'dinner', time: '21:00' },
        { ...meals[0], id: 'snack', type: 'snack', time: '17:30' },
        { ...meals[0], id: 'breakfast', type: 'breakfast', time: '08:00' },
      ],
    };

    expect(mealsForDay(timed, 7).map((meal) => meal.id)).toEqual(['breakfast', 'snack', 'late-dinner']);
  });

  it('returns an empty list without a plan or outside the week', () => {
    expect(mealsForDay(null, 3)).toEqual([]);
    expect(mealsForDay(nutritionPlan, null)).toEqual([]);
  });
});

describe('meal times', () => {
  it('drops the leading zero of the hour', () => {
    expect(formatTime('08:00')).toBe('8:00');
    expect(formatTime('17:30')).toBe('17:30');
    expect(formatTime('00:15')).toBe('0:15');
  });

  it('labels a meal with its time', () => {
    expect(mealHeading({ type: 'breakfast', time: '08:00' })).toBe('Desayuno · 8:00');
    expect(mealHeading({ type: 'dinner', time: '21:00' })).toBe('Cena · 21:00');
    expect(mealHeading({ type: 'lunch' })).toBe('Comida');
  });
});

describe('selector days', () => {
  it('uses the backend days in plan order', () => {
    const plan: NutritionPlan = {
      ...nutritionPlan,
      days: [...trainingDays].reverse().map(({ day, date }) => ({ day, date })),
    };

    expect(planDays(plan).map((item) => item.day)).toEqual([1, 2, 3, 4, 5, 6, 7]);
  });

  it('derives the dates from starts_on on older payloads', () => {
    const days = planDays({ ...nutritionPlan, starts_on: '2026-12-28' });

    expect(days[0]).toEqual({ day: 1, date: '2026-12-28' });
    expect(days[6]).toEqual({ day: 7, date: '2027-01-03' });
  });

  // Regression (NUTRI-023 T1): a legacy plan without starts_on comes back with
  // `days: []`; there are no dates to derive, so no days instead of a crash.
  it('has no days for a legacy plan without starts_on', () => {
    const legacy = { ...nutritionPlan, starts_on: null as unknown as string, days: [], today_day: null };

    expect(planDays(legacy)).toEqual([]);
  });

  it('labels each date with its weekday initial', () => {
    expect(['2026-10-19', '2026-10-20', '2026-10-21', '2026-10-22', '2026-10-23', '2026-10-24', '2026-10-25'].map(weekdayInitial))
      .toEqual(['L', 'M', 'X', 'J', 'V', 'S', 'D']);
  });

  it('defaults to today, or day 1 outside the week', () => {
    expect(defaultDay({ ...nutritionPlan, today_day: 3, period: 'current' })).toBe(3);
    expect(defaultDay({ ...nutritionPlan, today_day: null, period: 'finished' })).toBe(1);
    expect(defaultDay(null)).toBe(1);
  });

  it('parses an ISO date as a local calendar day', () => {
    const date = parseIsoDate('2026-12-16');

    expect([date.getFullYear(), date.getMonth(), date.getDate()]).toEqual([2026, 11, 16]);
  });
});

describe('plannedKcal', () => {
  it('sums the day plan', () => {
    expect(plannedKcal(mealsForDay(nutritionPlan, 7))).toBe(1_500);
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
    expect(mealLabel('snack')).toBe('Merienda');
    expect(sessionLabel('strength')).toBe('Fuerza');
    expect(sessionLabel('run')).toBe('Carrera');
    expect(sessionLabel('run_quality')).toBe('Carrera de calidad');
    expect(sessionLabel('unknown')).toBe('Entreno');
  });

  it('builds the workout meta line', () => {
    expect(workoutMeta(42, 6)).toBe('42 min · 6 ejercicios');
    expect(workoutMeta(42, 2)).toBe('42 min · 2 ejercicios');
    expect(workoutMeta(42, 0)).toBe('42 min');
  });

  it('leads with the duration: a 105-min run is not «1 ejercicio» (B52)', () => {
    expect(workoutMeta(105, 1)).toBe('105 min');
  });

  it('translates every backend session type (B53)', () => {
    // Sport::SESSION_TYPES in backend/app/models/sport.rb.
    const backendTypes = [
      'run', 'run_quality', 'long_run', 'hill_repeats', 'strength', 'mobility', 'technique', 'bag_work',
      'sparring', 'conditioning', 'match', 'simulation', 'wod', 'ride', 'intervals', 'long_ride', 'swim', 'recovery',
    ];

    expect(Object.keys(SESSION_KEYS).sort()).toEqual([...backendTypes].sort());
    for (const type of backendTypes) expect(sessionLabel(type)).not.toBe('Entreno');
    expect(sessionLabel('match')).toBe('Partido');
    expect(sessionLabel('long_run')).toBe('Tirada larga');
    expect(sessionTitle({ name: null, type: 'technique' })).toBe('Técnica');
    expect(sessionTitle({ name: '  ', type: 'something_new' })).toBe('Entreno');
  });
});

describe('sessionImages (B12)', () => {
  const withPhotos = (...urls: (string | null)[]) => ({
    exercises: urls.map((url) => ({ exercise: { image_url: url } })) as TrainingPlan['sessions'][number]['exercises'],
  });

  it('gives each session a photo no earlier session uses', () => {
    expect(sessionImages([withPhotos('a.jpg', 'b.jpg'), withPhotos('a.jpg', 'c.jpg')])).toEqual(['a.jpg', 'c.jpg']);
  });

  it('falls back to the placeholder when only a repeated photo is left', () => {
    expect(sessionImages([withPhotos('a.jpg'), withPhotos(null, 'a.jpg'), withPhotos()])).toEqual(['a.jpg', null, null]);
  });
});

describe('joinList', () => {
  it('joins the parts in plain Spanish', () => {
    expect(joinList(['tu entreno'])).toBe('tu entreno');
    expect(joinList(['tu entreno', 'tu racha'])).toBe('tu entreno y tu racha');
    expect(joinList(['tu entreno', 'tu racha', 'tus avisos'])).toBe('tu entreno, tu racha y tus avisos');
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

describe('workoutMeta without a duration', () => {
  it('shows only the exercises', () => {
    expect(workoutMeta(null, 4)).toBe('4 ejercicios');
    expect(workoutMeta(null, 1)).toBe('1 ejercicio');
  });
});

describe('training week (NUTRI-111)', () => {
  const session = (id: string, day: number) => ({
    id,
    day,
    type: 'strength',
    duration_minutes: 30,
    exercises: [],
  });
  const week: TrainingPlan = {
    id: 't1',
    starts_on: '2026-10-19',
    week: 1,
    status: 'active',
    today_day: 3,
    sessions: [session('s5', 5), session('s1', 1), session('s3b', 3), session('s3a', 3)],
    days: Array.from({ length: 7 }, (_, index) => ({
      day: index + 1,
      date: `2026-10-${19 + index}`,
      rest: ![1, 3, 5].includes(index + 1),
      session_ids: index + 1 === 3 ? ['s3a', 's3b'] : undefined,
      session_id: index + 1 === 1 ? 's1' : index + 1 === 5 ? 's5' : index + 1 === 3 ? 's3a' : null,
    })),
  };
  const wednesday = new Date(2026, 9, 21, 10);

  it('orders the sessions by day and by the day\'s own order', () => {
    expect(weekSessions(week).map((item) => item.id)).toEqual(['s1', 's3a', 's3b', 's5']);
    expect(weekSessions(null)).toEqual([]);
  });

  it('finds the next session after a plan day, or none', () => {
    expect(nextSession(week, 3)?.id).toBe('s5');
    expect(nextSession(week, 5)).toBeNull();
    expect(nextSession(week, null)).toBeNull();
  });

  it('dates a session from the plan days or from starts_on', () => {
    expect(sessionDate(week, { day: 5 })).toBe('2026-10-23');
    expect(sessionDate({ ...week, days: undefined }, { day: 7 })).toBe('2026-10-25');
    expect(sessionDate({ ...week, days: undefined, starts_on: '' }, { day: 2 })).toBeNull();
  });

  it('titles today\'s session «Entreno de hoy» and any other by its day', () => {
    expect(trainingTitle(week, { day: 3 }, wednesday)).toBe('Entreno de hoy');
    expect(trainingTitle(week, { day: 1 }, wednesday)).toBe('Entreno del lunes 19');
    // Outside the plan week no session is today's.
    expect(trainingTitle({ ...week, today_day: null }, { day: 3 }, wednesday)).toBe('Entreno del miércoles 21');
    // Older payloads without today_day compare the date.
    expect(trainingTitle({ ...week, today_day: undefined }, { day: 3 }, wednesday)).toBe('Entreno de hoy');
  });
});
