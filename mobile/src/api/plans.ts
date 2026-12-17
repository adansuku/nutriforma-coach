import { request } from './client';

// Completion state (NUTRI-024). Optional so payloads from before the backend
// shipped it still parse; a missing value reads as "not done".
export type CompletionState = {
  completed?: boolean;
  completed_at?: string | null;
};

export type Macros = {
  kcal: number;
  protein: number;
  carbs: number;
  fat: number;
};

// Consumed vs target of one plan day, computed by the backend over the meals
// marked as done (current recipe x servings). The app only paints it.
export type DayIntake = {
  day: number;
  consumed: Macros;
  target: Macros;
};

// Where the plan week stands against the request's "today" (NUTRI-023). The
// backend computes it from `starts_on` and the X-Time-Zone header.
export type PlanPeriod = 'upcoming' | 'current' | 'finished';

// Calendar fields shared by both plan details (NUTRI-023). Optional so older
// payloads still parse; the screens read them and never compute the day.
export type PlanCalendar = {
  ends_on?: string;
  /** Plan day (1–7) that is today; null outside the plan week. */
  today_day?: number | null;
  period?: PlanPeriod;
};

/** One of the seven days of a training plan; `rest` marks an explicit rest day. */
export type TrainingDay = {
  day: number;
  date: string;
  rest: boolean;
  session_id: string | null;
};

/** One of the seven days of a nutrition plan. */
export type NutritionDay = {
  day: number;
  date: string;
};

export type PlannedExercise = CompletionState & {
  session_exercise_id: string;
  exercise: {
    id: string;
    name: string;
    muscle_group: string | null;
    equipment: string | null;
    type: string | null;
    image_url: string | null;
  };
  sets: number | null;
  reps: string | null;
  rpe: number | null;
  rest_seconds: number | null;
};

export type TrainingSession = CompletionState & {
  id: string;
  day: number;
  date?: string;
  type: string;
  duration_minutes: number | null;
  exercises: PlannedExercise[];
};

export type TrainingPlan = PlanCalendar & {
  id: string;
  starts_on: string;
  week: number;
  status: string;
  sessions: TrainingSession[];
  /** Always seven entries when present (NUTRI-023). */
  days?: TrainingDay[];
};

export type PlannedMeal = CompletionState & {
  id: string;
  day: number;
  date?: string;
  /** "HH:MM" from the profile meal times (NUTRI-023). */
  time?: string;
  type: string;
  recipe: {
    id: string;
    name: string;
    kcal: number;
    protein: number;
    carbs: number;
    fat: number;
    tags: string[];
    image_url: string | null;
  };
};

export type NutritionPlan = PlanCalendar & {
  id: string;
  starts_on: string;
  week: number;
  target_kcal: number;
  protein: number;
  carbs: number;
  fat: number;
  // Ordered by day, then time, by the backend.
  meals: PlannedMeal[];
  /** Always seven entries when present (NUTRI-023). */
  days?: NutritionDay[];
  // One entry per plan day with meals (NUTRI-024); absent on older payloads.
  intake_by_day?: DayIntake[];
  // Only in the POST /nutrition-plans/generate response (NUTRI-022): meal
  // slots the diet/allergy filter left without an eligible recipe.
  unfilled_meals?: UnfilledMeal[];
};

export type UnfilledMeal = { day: number; type: string };

/** Row of `GET /training-plans` and `GET /nutrition-plans`. */
export type PlanListItem = {
  id: string;
  starts_on?: string;
  ends_on?: string;
};

export async function latestTrainingPlan(): Promise<TrainingPlan | null> {
  const list = await request<PlanListItem[]>('/training-plans');
  if (list.length === 0) return null;
  return request<TrainingPlan>(`/training-plans/${list[0].id}`);
}

export async function getTrainingPlan(id: string): Promise<TrainingPlan> {
  return request<TrainingPlan>(`/training-plans/${id}`);
}

export async function generateTrainingPlan(): Promise<TrainingPlan> {
  return request<TrainingPlan>('/training-plans/generate', { method: 'POST', body: {} });
}

export async function latestNutritionPlan(): Promise<NutritionPlan | null> {
  const list = await request<PlanListItem[]>('/nutrition-plans');
  if (list.length === 0) return null;
  return request<NutritionPlan>(`/nutrition-plans/${list[0].id}`);
}

export async function getNutritionPlan(id: string): Promise<NutritionPlan> {
  return request<NutritionPlan>(`/nutrition-plans/${id}`);
}

export async function generateNutritionPlan(): Promise<NutritionPlan> {
  return request<NutritionPlan>('/nutrition-plans/generate', { method: 'POST', body: {} });
}
