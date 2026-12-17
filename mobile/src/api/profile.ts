import { ApiError, request } from './client';

// Meal slots with a time of day (NUTRI-023). Same keys as `Meal::TYPES`.
export type MealType = 'breakfast' | 'lunch' | 'snack' | 'dinner';
/** "HH:MM" per meal slot. The backend always returns the four (defaults + overrides). */
export type MealTimes = Record<MealType, string>;

export type Profile = {
  id: string;
  user_id: string;
  age: number | null;
  sex: string | null;
  weight: number | null;
  height: number | null;
  body_fat_pct: number | null;
  goal: string | null;
  sport: string | null;
  level: string | null;
  days_per_week: number | null;
  session_minutes: number | null;
  equipment: string | null;
  // Closed values since NUTRI-022 (backend validates them). The wizard still
  // collects free text until the chip selector lands (NUTRI-067).
  diet_prefs: string[];
  allergies: string[];
  // Optional so payloads from before NUTRI-023 still parse.
  meal_times?: MealTimes;
};

// Fields the onboarding wizard sends. Optionals may be omitted.
export type ProfileInput = {
  age: number;
  sex: string;
  weight: number;
  height: number;
  goal: string;
  sport: string;
  level: string;
  days_per_week: number;
  session_minutes: number;
  equipment: string;
  body_fat_pct?: number;
  // Free text for now: the backend only accepts arrays of closed values and
  // ignores a plain string. NUTRI-067 replaces this with a chip selector.
  diet_prefs?: string;
  allergies?: string;
};

// Returns the user's profile, or null if they don't have one yet (404).
export async function getProfile(): Promise<Profile | null> {
  try {
    return await request<Profile>('/profiles/me');
  } catch (e) {
    if (e instanceof ApiError && e.status === 404) return null;
    throw e;
  }
}

export async function createProfile(input: ProfileInput): Promise<Profile> {
  return request<Profile>('/profiles', { method: 'POST', body: { profile: input } });
}

export async function updateProfile(input: Partial<ProfileInput>): Promise<Profile> {
  return request<Profile>('/profiles', { method: 'PUT', body: { profile: input } });
}

// Saves only the meal times (partial update allowed). The backend answers 422
// with a translated `{ error }` on an unknown slot or a time that is not HH:MM,
// and does not regenerate the plans for this change.
export async function updateMealTimes(mealTimes: Partial<MealTimes>): Promise<Profile> {
  return request<Profile>('/profiles', { method: 'PUT', body: { profile: { meal_times: mealTimes } } });
}
