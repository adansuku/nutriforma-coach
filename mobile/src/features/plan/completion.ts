import type { CompletionState, DayIntake, NutritionPlan, PlannedExercise, TrainingPlan } from '@/api/plans';

// Pure, immutable updates of the completion state held by the plan screens
// (NUTRI-024). The backend computes everything; these helpers only copy the
// optimistic guess or the API answer into the plan already on screen.

type State = { completed: boolean; completed_at: string | null };

/** A missing flag (older payloads) reads as "not done". */
export function isDone(item: CompletionState | null | undefined): boolean {
  return item?.completed === true;
}

export function pendingExercises(exercises: PlannedExercise[]): PlannedExercise[] {
  return exercises.filter((exercise) => !isDone(exercise));
}

export function withExerciseState(plan: TrainingPlan, sessionExerciseId: string, state: State): TrainingPlan {
  return {
    ...plan,
    sessions: plan.sessions.map((session) =>
      session.exercises.some((item) => item.session_exercise_id === sessionExerciseId)
        ? {
            ...session,
            exercises: session.exercises.map((item) =>
              item.session_exercise_id === sessionExerciseId ? { ...item, ...state } : item,
            ),
          }
        : session,
    ),
  };
}

export function withSessionState(plan: TrainingPlan, sessionId: string, state: State): TrainingPlan {
  return {
    ...plan,
    sessions: plan.sessions.map((session) => (session.id === sessionId ? { ...session, ...state } : session)),
  };
}

export function withMealState(plan: NutritionPlan, mealId: string, state: State): NutritionPlan {
  return {
    ...plan,
    meals: plan.meals.map((meal) => (meal.id === mealId ? { ...meal, ...state } : meal)),
  };
}

/** Replaces (or adds) the intake of `intake.day` with the API's answer. */
export function withDayIntake(plan: NutritionPlan, intake: DayIntake): NutritionPlan {
  const others = (plan.intake_by_day ?? []).filter((entry) => entry.day !== intake.day);

  return { ...plan, intake_by_day: [...others, intake].sort((a, b) => a.day - b.day) };
}
