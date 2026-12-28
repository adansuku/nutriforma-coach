import { request } from './client';
import type { DayIntake } from './plans';

// Completion endpoints (NUTRI-024). PUT marks, DELETE unmarks; both are
// idempotent and answer 200 with the resulting state, so the screens can
// trust the response over their optimistic guess.

export type SessionCompletion = {
  session_id: string;
  completed: boolean;
  completed_at: string | null;
};

// Marking the last pending exercise completes the session on the backend
// (and unmarking one reopens it only if it was auto-completed), so the
// response carries the session state too.
export type ExerciseCompletion = {
  session_exercise_id: string;
  completed: boolean;
  completed_at: string | null;
  session: { id: string; completed: boolean; completed_at: string | null };
};

export type MealCompletion = {
  meal_id: string;
  completed: boolean;
  completed_at: string | null;
  intake: DayIntake;
};

export async function completeExercise(sessionExerciseId: string): Promise<ExerciseCompletion> {
  return request<ExerciseCompletion>(`/session-exercises/${sessionExerciseId}/completion`, { method: 'PUT' });
}

export async function uncompleteExercise(sessionExerciseId: string): Promise<ExerciseCompletion> {
  return request<ExerciseCompletion>(`/session-exercises/${sessionExerciseId}/completion`, { method: 'DELETE' });
}

export async function completeSession(sessionId: string): Promise<SessionCompletion> {
  return request<SessionCompletion>(`/sessions/${sessionId}/completion`, { method: 'PUT' });
}

export async function uncompleteSession(sessionId: string): Promise<SessionCompletion> {
  return request<SessionCompletion>(`/sessions/${sessionId}/completion`, { method: 'DELETE' });
}

export async function completeMeal(mealId: string): Promise<MealCompletion> {
  return request<MealCompletion>(`/meals/${mealId}/completion`, { method: 'PUT' });
}

export async function uncompleteMeal(mealId: string): Promise<MealCompletion> {
  return request<MealCompletion>(`/meals/${mealId}/completion`, { method: 'DELETE' });
}
