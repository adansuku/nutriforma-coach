import type {
  CompletionState,
  DayIntake,
  NutritionPlan,
  PlannedExercise,
  TrainingPlan,
  TrainingSession,
} from '@/api/plans';

// Pure, immutable updates of the completion state held by the plan screens
// (NUTRI-024). The backend computes everything; these helpers only copy the
// optimistic guess or the API answer into the plan already on screen.

type State = { completed: boolean; completed_at: string | null };

/** A missing flag (older payloads) reads as "not done". */
export function isDone(item: CompletionState | null | undefined): boolean {
  return item?.completed === true;
}

/** Skipped only counts while the session is not completed. */
export function isSkipped(session: TrainingSession | null | undefined): boolean {
  return session?.skipped === true && !isDone(session);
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

type SessionState = State & Pick<TrainingSession, 'skipped' | 'feedback'>;

// Mirrors the backend rules so local state stays consistent until the next
// fetch: done clears `skipped`; unmarking clears `rpe` and keeps the comment.
// Explicit fields in `state` (API answers, rollbacks) win.
function applySessionState(session: TrainingSession, state: SessionState): TrainingSession {
  const next = { ...session };
  if (state.completed) next.skipped = false;
  else if (isDone(session) && session.feedback) next.feedback = { ...session.feedback, rpe: null };

  return { ...next, ...state };
}

export function withSessionState(plan: TrainingPlan, sessionId: string, state: SessionState): TrainingPlan {
  return {
    ...plan,
    sessions: plan.sessions.map((session) =>
      session.id === sessionId ? applySessionState(session, state) : session,
    ),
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
