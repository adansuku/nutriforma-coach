import { request } from './client';

// Substitution::REASONS on the backend — a single shared enum, not split by
// type. Screens filter which subset makes sense per exercise/meal.
export type SubstitutionReason = 'disliked' | 'no_equipment' | 'injury' | 'missing_ingredients' | 'no_time' | 'other';

export type SubstituteResult = { substitution_id: string };

// Body sent flat, no resource wrapper — matches
// params.require(:exercise_id)/(:recipe_id) on the backend controllers.
export async function substituteExercise(
  sessionExerciseId: string,
  input: { exercise_id: string; reason?: SubstitutionReason },
): Promise<SubstituteResult> {
  return request<SubstituteResult>(`/session-exercises/${sessionExerciseId}/substitute`, {
    method: 'POST',
    body: input,
  });
}

export async function substituteMeal(
  mealId: string,
  input: { recipe_id: string; reason?: SubstitutionReason },
): Promise<SubstituteResult> {
  return request<SubstituteResult>(`/meals/${mealId}/substitute`, {
    method: 'POST',
    body: input,
  });
}
