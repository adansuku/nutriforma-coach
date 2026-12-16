import type { DayIntake, NutritionPlan, TrainingPlan, TrainingSession } from '@/api/plans';
import { t, type Key } from '@/i18n';

const DAY_MS = 86_400_000;

const WEEKDAY_KEYS: Key[] = [
  'date.weekday.monday',
  'date.weekday.tuesday',
  'date.weekday.wednesday',
  'date.weekday.thursday',
  'date.weekday.friday',
  'date.weekday.saturday',
  'date.weekday.sunday',
];

export const MONTH_KEYS: Key[] = [
  'date.month.january',
  'date.month.february',
  'date.month.march',
  'date.month.april',
  'date.month.may',
  'date.month.june',
  'date.month.july',
  'date.month.august',
  'date.month.september',
  'date.month.october',
  'date.month.november',
  'date.month.december',
];

const MEAL_KEYS: Record<string, Key> = {
  breakfast: 'meal.breakfast',
  lunch: 'meal.lunch',
  dinner: 'meal.dinner',
  snack: 'meal.snack',
};

const SESSION_KEYS: Record<string, Key> = {
  strength: 'session.strength',
  run: 'session.run',
  run_quality: 'session.run_quality',
  mobility: 'session.mobility',
};

const MEAL_ORDER: Record<string, number> = { breakfast: 0, lunch: 1, dinner: 2, snack: 3 };

/**
 * Plan day (1–7) that `today` falls on. `starts_on` is the generation date and
 * session days are 1-based from it, so day 1 is `starts_on`. Dates before the
 * start clamp to day 1. NUTRI-023 should make this the backend's job.
 */
export function planDayIndex(startsOn: string, today: Date): number {
  const start = new Date(`${startsOn.slice(0, 10)}T00:00:00`);
  const startUtc = Date.UTC(start.getFullYear(), start.getMonth(), start.getDate());
  const todayUtc = Date.UTC(today.getFullYear(), today.getMonth(), today.getDate());
  const diffDays = Math.floor((todayUtc - startUtc) / DAY_MS);
  if (diffDays < 0) return 1;

  return (diffDays % 7) + 1;
}

export function sessionForToday(plan: TrainingPlan | null, today: Date): TrainingSession | null {
  if (!plan || plan.sessions.length === 0) return null;
  const day = planDayIndex(plan.starts_on, today);

  return plan.sessions.find((session) => session.day === day) ?? null;
}

/**
 * Meals of the given plan day. The caller derives the index from the
 * nutrition plan's own `starts_on` (the API returns it).
 */
export function mealsForToday(
  plan: NutritionPlan | null,
  dayIndex: number,
): NutritionPlan['meals'] {
  if (!plan) return [];

  return plan.meals
    .filter((meal) => meal.day === dayIndex)
    .sort((a, b) => (MEAL_ORDER[a.type] ?? 9) - (MEAL_ORDER[b.type] ?? 9));
}

/** 2340 -> "2 340" (documented thousand separator, no abbreviation). */
export function formatNumber(value: number): string {
  return String(Math.round(value)).replace(/\B(?=(\d{3})+(?!\d))/g, ' ');
}

export function plannedKcal(meals: NutritionPlan['meals']): number {
  return meals.reduce((total, meal) => total + meal.recipe.kcal, 0);
}

/**
 * Consumed vs target of a plan day as computed by the backend
 * (`intake_by_day`, NUTRI-024). Null on older payloads: callers fall back to
 * the planned kcal.
 */
export function intakeForDay(plan: NutritionPlan | null, dayIndex: number): DayIntake | null {
  return plan?.intake_by_day?.find((entry) => entry.day === dayIndex) ?? null;
}

/** The weekly check-in is due when there is none or the last one is 7+ days old. */
export function needsCheckin(lastDate: string | null, today: Date): boolean {
  if (!lastDate) return true;
  const [year, month, day] = lastDate.slice(0, 10).split('-').map(Number);
  const last = Date.UTC(year, month - 1, day);
  const now = Date.UTC(today.getFullYear(), today.getMonth(), today.getDate());

  return (now - last) / DAY_MS >= 7;
}

/** "lunes 26 de octubre" — never 26/10. */
export function longDate(date: Date): string {
  return t('hoy.date', {
    weekday: t(WEEKDAY_KEYS[(date.getDay() + 6) % 7]),
    day: date.getDate(),
    month: t(MONTH_KEYS[date.getMonth()]),
  });
}

export function mealLabel(type: string): string {
  return t(MEAL_KEYS[type] ?? 'meal.other');
}

export function sessionLabel(type: string): string {
  return t(SESSION_KEYS[type] ?? 'session.other');
}

export function workoutMeta(minutes: number, exercises: number): string {
  // Run sessions have no exercises; only the duration applies.
  if (exercises === 0) return t('hoy.workoutDuration', { minutes });
  if (exercises === 1) return t('hoy.workoutMetaOne', { minutes });

  return t('hoy.workoutMeta', { minutes, count: exercises });
}
