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
};

export async function listGoals(): Promise<Goal[]> {
  return request<Goal[]>('/profiles/goals');
}
