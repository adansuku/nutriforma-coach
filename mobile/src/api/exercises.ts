import { request } from './client';

// Mirrors ExerciseSerializer::FIELDS.
export type Exercise = {
  id: string;
  name: string;
  type: string | null;
  muscle_group: string | null;
  equipment: string | null;
  sport: string | null;
  level: string | null;
  // How the exercise is prescribed (NUTRI-049), e.g. boxing → rounds, work_seconds.
  metrics: string[];
  video_url: string | null;
  image_url: string | null;
};

export async function listExercises(params?: { muscle_group?: string; alternative_to?: string }): Promise<Exercise[]> {
  const qs = params ? new URLSearchParams(params as Record<string, string>).toString() : '';
  return request<Exercise[]>(`/exercises${qs ? `?${qs}` : ''}`);
}

// Mirrors ExerciseSerializer.detail: list fields + the method.
export type ExerciseDetail = Exercise & {
  /** One step per line; null when the exercise has none. */
  instructions: string | null;
};

export async function getExercise(id: string): Promise<ExerciseDetail> {
  return request<ExerciseDetail>(`/exercises/${id}`);
}
