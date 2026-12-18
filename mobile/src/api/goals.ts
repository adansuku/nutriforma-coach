import { request } from './client';

// Mirrors GoalSerializer. `weeks_available` is computed live from the target
// date, so it is authoritative for the countdown.
export type Goal = {
  id: string;
  profile_id: string;
  event_type: string;
  target_date: string;
  target_metric: string | null;
  starting_level: string | null;
  priority: number | null;
  status: string;
  viability: {
    status: string;
    message: string | null;
    min_weeks_required: number | null;
    weeks_available: number | null;
  };
  // Phase of the periodised plan that contains today; null before the first
  // phase starts or after the last one ends.
  current_phase: GoalPhase | null;
};

export type GoalPhase = {
  phase_type: 'base' | 'build' | 'peak' | 'taper';
  starts_on: string;
  ends_on: string;
};

export type GoalInput = {
  event_type: string;
  target_date: string;
  starting_level: string;
};

export async function listGoals(): Promise<Goal[]> {
  return request<Goal[]>('/profiles/goals');
}

export async function createGoal(input: GoalInput): Promise<Goal> {
  return request<Goal>('/profiles/goals', { method: 'POST', body: { goal: input } });
}

export async function updateGoal(id: string, input: Partial<GoalInput>): Promise<Goal> {
  return request<Goal>(`/profiles/goals/${id}`, { method: 'PATCH', body: { goal: input } });
}

export async function deleteGoal(id: string): Promise<void> {
  return request<void>(`/profiles/goals/${id}`, { method: 'DELETE' });
}
