import type {
  DayIntake,
  NutritionDay,
  NutritionPlan,
  PlanCalendar,
  PlanPeriod,
  PlannedMeal,
  TrainingPlan,
  TrainingSession,
} from '@/api/plans';
import { t, type Key } from '@/i18n';

const DAY_MS = 86_400_000;

export const WEEKDAY_KEYS: Key[] = [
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

/**
 * Every session type the backend knows (`Sport::SESSION_TYPES`, B53). A type
 * missing here reads as «Entreno» (`session.other`).
 */
export const SESSION_KEYS: Record<string, Key> = {
  run: 'session.run',
  run_quality: 'session.run_quality',
  long_run: 'session.long_run',
  hill_repeats: 'session.hill_repeats',
  strength: 'session.strength',
  mobility: 'session.mobility',
  technique: 'session.technique',
  bag_work: 'session.bag_work',
  sparring: 'session.sparring',
  conditioning: 'session.conditioning',
  match: 'session.match',
  simulation: 'session.simulation',
  wod: 'session.wod',
  ride: 'session.ride',
  intervals: 'session.intervals',
  long_ride: 'session.long_ride',
  swim: 'session.swim',
  recovery: 'session.recovery',
};

// Fallback order when a meal has no `time` (payloads before NUTRI-023). It
// matches the default meal times: breakfast, lunch, snack, dinner.
const MEAL_ORDER: Record<string, number> = { breakfast: 0, lunch: 1, snack: 2, dinner: 3 };

const WEEKDAY_INITIAL_KEYS: Key[] = [
  'date.weekdayInitial.monday',
  'date.weekdayInitial.tuesday',
  'date.weekdayInitial.wednesday',
  'date.weekdayInitial.thursday',
  'date.weekdayInitial.friday',
  'date.weekdayInitial.saturday',
  'date.weekdayInitial.sunday',
];

/** "2026-12-16" -> local midnight of that calendar day (no time-zone shift). */
export function parseIsoDate(iso: string): Date {
  const [year, month, day] = iso.slice(0, 10).split('-').map(Number);

  return new Date(year, month - 1, day);
}

/**
 * Plan day (1–7) that is today, as the backend computed it (NUTRI-023): null
 * outside the plan week. A payload from before NUTRI-023 has no `today_day`
 * at all and reads as day 1, the old "show the first day" behaviour.
 */
export function planToday(plan: PlanCalendar | null): number | null {
  if (!plan) return null;
  if (plan.today_day === undefined) return 1;

  return plan.today_day;
}

/** Where the plan week stands; older payloads count as the current week. */
export function planPeriod(plan: PlanCalendar): PlanPeriod {
  return plan.period ?? 'current';
}

export type WeekOverview =
  | { period: 'current' }
  | { period: 'upcoming'; startsOn: string }
  | { period: 'finished' };

/**
 * State of Hoy from both plans: any plan in its week makes it "current";
 * otherwise a plan still to come wins ("upcoming", earliest start); and only
 * when every plan is past, the week has finished.
 */
export function weekOverview(plans: (TrainingPlan | NutritionPlan | null)[]): WeekOverview {
  const present = plans.filter((plan): plan is TrainingPlan | NutritionPlan => plan !== null);
  if (present.length === 0 || present.some((plan) => planPeriod(plan) === 'current')) {
    return { period: 'current' };
  }

  const upcoming = present
    .filter((plan) => planPeriod(plan) === 'upcoming')
    .map((plan) => plan.starts_on)
    .sort();
  if (upcoming.length > 0) return { period: 'upcoming', startsOn: upcoming[0] };

  return { period: 'finished' };
}

/**
 * Sessions of a plan day, in order; empty on a rest day. The backend's `days`
 * decides (explicit `rest`, `session_ids`); older payloads carry only
 * `session_id` or no `days` at all.
 */
export function sessionsForDay(plan: TrainingPlan | null, day: number | null): TrainingSession[] {
  if (!plan || day === null) return [];
  const entry = plan.days?.find((item) => item.day === day);
  if (!entry) return plan.sessions.filter((session) => session.day === day);
  if (entry.rest) return [];
  const ids = entry.session_ids?.length ? entry.session_ids : entry.session_id ? [entry.session_id] : [];

  return ids.flatMap((id) => plan.sessions.find((session) => session.id === id) ?? []);
}

/** First session of a plan day, or null when that day is a rest day. */
export function sessionForDay(plan: TrainingPlan | null, day: number | null): TrainingSession | null {
  return sessionsForDay(plan, day)[0] ?? null;
}

/** Meals of a plan day, by time of day ("08:00" < "14:00"), then by slot. */
export function mealsForDay(plan: NutritionPlan | null, day: number | null): PlannedMeal[] {
  if (!plan || day === null) return [];

  return plan.meals
    .filter((meal) => meal.day === day)
    .sort((a, b) => {
      if (a.time && b.time && a.time !== b.time) return a.time < b.time ? -1 : 1;

      return (MEAL_ORDER[a.type] ?? 9) - (MEAL_ORDER[b.type] ?? 9);
    });
}

/** "08:00" -> "8:00", "21:30" -> "21:30" (no leading zero on the hour). */
export function formatTime(time: string): string {
  const match = /^(\d{1,2}):(\d{2})$/.exec(time);
  if (!match) return time;

  return `${Number(match[1])}:${match[2]}`;
}

/** "Desayuno · 8:00"; just "Desayuno" when the payload has no time. */
export function mealHeading(meal: Pick<PlannedMeal, 'type' | 'time'>): string {
  if (!meal.time) return mealLabel(meal.type);

  return t('hoy.mealAt', { meal: mealLabel(meal.type), time: formatTime(meal.time) });
}

/**
 * The seven days of a nutrition plan, in plan order (day 1 = `starts_on`).
 * Older payloads without `days` get them from `starts_on`: plain calendar
 * arithmetic, not a guess of which day is today.
 */
export function planDays(plan: NutritionPlan): NutritionDay[] {
  if (plan.days && plan.days.length > 0) return [...plan.days].sort((a, b) => a.day - b.day);
  // A legacy plan without starts_on has no calendar (the backend sends `days: []`).
  if (!plan.starts_on) return [];
  const start = parseIsoDate(plan.starts_on);

  return Array.from({ length: 7 }, (_, index) => {
    const date = new Date(start.getFullYear(), start.getMonth(), start.getDate() + index);

    return { day: index + 1, date: isoDate(date) };
  });
}

/** Day selected when Comidas de la semana opens: today, or day 1 outside the week. */
export function defaultDay(plan: NutritionPlan | null): number {
  return planToday(plan) ?? 1;
}

/** "2026-12-16" (a Wednesday) -> "X". */
export function weekdayInitial(iso: string): string {
  return t(WEEKDAY_INITIAL_KEYS[(parseIsoDate(iso).getDay() + 6) % 7]);
}

function isoDate(date: Date): string {
  const month = String(date.getMonth() + 1).padStart(2, '0');
  const day = String(date.getDate()).padStart(2, '0');

  return `${date.getFullYear()}-${month}-${day}`;
}

/** 2340 -> "2 340" (documented thousand separator, no abbreviation). */
export function formatNumber(value: number): string {
  return String(Math.round(value)).replace(/\B(?=(\d{3})+(?!\d))/g, ' ');
}

export function plannedKcal(meals: NutritionPlan['meals']): number {
  return meals.reduce((total, meal) => total + mealKcal(meal), 0);
}

/** The backend's kcal of the served portions; older payloads: the recipe's. */
export function mealKcal(meal: PlannedMeal): number {
  return meal.kcal ?? meal.recipe.kcal;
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

/** Session type in words («Tirada larga»); «Entreno» for a type the app does not know. */
export function sessionLabel(type: string): string {
  return t(SESSION_KEYS[type] ?? 'session.other');
}

/** The session's own name; its type in words when it has none. */
export function sessionTitle(session: Pick<TrainingSession, 'name' | 'type'>): string {
  return session.name?.trim() || sessionLabel(session.type);
}

function exerciseCount(count: number): string {
  return count === 1 ? t('hoy.workoutExercisesOne') : t('hoy.workoutExercises', { count });
}

/**
 * One line under a session card (B52). The duration leads: a 105-min run with
 * its single «exercise» says «105 min», never «1 ejercicio». The count is only
 * added when the session is a list of exercises (two or more), or when there
 * is no duration to show; a coach session may have none, never «0 min».
 */
export function workoutMeta(minutes: number | null, exercises: number): string {
  if (minutes === null) return exerciseCount(exercises);
  if (exercises < 2) return t('hoy.workoutDuration', { minutes });

  return t('hoy.workoutMeta', { minutes, count: exercises });
}

/**
 * Photo of each session card (B12). Sessions carry no image of their own, so
 * each one takes the first exercise photo that no earlier session of the list
 * already uses; null (the card's placeholder) when none is left, so two
 * different sessions never show the same picture.
 */
export function sessionImages(sessions: Pick<TrainingSession, 'exercises'>[]): (string | null)[] {
  const used = new Set<string>();

  return sessions.map((session) => {
    const url = session.exercises
      .map((item) => item.exercise.image_url)
      .find((candidate): candidate is string => Boolean(candidate) && !used.has(candidate as string));
    if (!url) return null;
    used.add(url);

    return url;
  });
}

/**
 * Calendar date of a session ("YYYY-MM-DD"): its own `date`, its plan day's,
 * or plain arithmetic from `starts_on` on older payloads; null without any.
 */
export function sessionDate(plan: TrainingPlan, session: Pick<TrainingSession, 'day' | 'date'>): string | null {
  if (session.date) return session.date;
  const entry = plan.days?.find((item) => item.day === session.day);
  if (entry?.date) return entry.date;
  if (!plan.starts_on) return null;
  const start = parseIsoDate(plan.starts_on);

  return isoDate(new Date(start.getFullYear(), start.getMonth(), start.getDate() + session.day - 1));
}

/**
 * Whether a session is today's: the backend's `today_day` decides (NUTRI-023);
 * older payloads without it compare the session's date with `today`.
 */
export function isSessionToday(
  plan: TrainingPlan,
  session: Pick<TrainingSession, 'day' | 'date'>,
  today: Date,
): boolean {
  if (plan.today_day !== undefined) return plan.today_day === session.day;

  return sessionDate(plan, session) === isoDate(today);
}

/** "2026-10-19" -> "lunes 19" (weekday in words, no month). */
export function weekdayAndDay(iso: string): string {
  const date = parseIsoDate(iso);

  return t('training.sessionDay', { weekday: t(WEEKDAY_KEYS[(date.getDay() + 6) % 7]), day: date.getDate() });
}

/**
 * Title of the training detail (B18): «Entreno de hoy» only for today's
 * session; any other one says its day («Entreno del lunes 19»).
 */
export function trainingTitle(plan: TrainingPlan, session: Pick<TrainingSession, 'day' | 'date'>, today: Date): string {
  if (isSessionToday(plan, session, today)) return t('training.title');
  const iso = sessionDate(plan, session);
  if (!iso) return t('training.titleUndated');
  const date = parseIsoDate(iso);

  return t('training.titleOn', { weekday: t(WEEKDAY_KEYS[(date.getDay() + 6) % 7]), day: date.getDate() });
}

/** Every session of the plan week in plan order: by day, then the day's order. */
export function weekSessions(plan: TrainingPlan | null): TrainingSession[] {
  if (!plan) return [];
  const days = [...new Set(plan.sessions.map((session) => session.day))].sort((a, b) => a - b);

  return days.flatMap((day) => sessionsForDay(plan, day));
}

/** First session after the given plan day (B54, rest day); null when none is left. */
export function nextSession(plan: TrainingPlan | null, afterDay: number | null): TrainingSession | null {
  if (afterDay === null) return null;

  return weekSessions(plan).find((session) => session.day > afterDay) ?? null;
}

/** ["tu entreno", "tu racha", "tus avisos"] -> "tu entreno, tu racha y tus avisos". */
export function joinList(items: string[]): string {
  if (items.length <= 1) return items[0] ?? '';

  return t('hoy.partialErrorList', { items: items.slice(0, -1).join(', '), last: items[items.length - 1] });
}
