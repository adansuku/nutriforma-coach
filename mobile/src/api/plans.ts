import { request } from './client';

export type PlannedExercise = {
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

export type TrainingSession = {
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

export type NutritionPlan = {
  id: string;
  starts_on: string;
  week: number;
  target_kcal: number;
  protein: number;
  carbs: number;
  fat: number;
  meals: {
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
  }[];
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
