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
  type: string;
  duration_minutes: number | null;
  exercises: PlannedExercise[];
};

export type TrainingPlan = {
  id: string;
  starts_on: string;
  week: number;
  status: string;
  sessions: TrainingSession[];
};

export type PlannedMeal = CompletionState & {
  id: string;
  day: number;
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

export type NutritionPlan = {
  id: string;
  starts_on: string;
  week: number;
  target_kcal: number;
  protein: number;
  carbs: number;
  fat: number;
  meals: PlannedMeal[];
  // One entry per plan day with meals (NUTRI-024); absent on older payloads.
  intake_by_day?: DayIntake[];
};

export async function latestTrainingPlan(): Promise<TrainingPlan | null> {
  const list = await request<{ id: string }[]>('/training-plans');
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
  const list = await request<{ id: string }[]>('/nutrition-plans');
  if (list.length === 0) return null;
  return request<NutritionPlan>(`/nutrition-plans/${list[0].id}`);
}

export async function getNutritionPlan(id: string): Promise<NutritionPlan> {
  return request<NutritionPlan>(`/nutrition-plans/${id}`);
}

export async function generateNutritionPlan(): Promise<NutritionPlan> {
  return request<NutritionPlan>('/nutrition-plans/generate', { method: 'POST', body: {} });
}
