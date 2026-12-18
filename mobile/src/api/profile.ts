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
  // Closed values since NUTRI-022 (backend validates them); the wizard picks
  // them with chips (NUTRI-067, see constants/profile-options).
  diet_prefs: string[];
  allergies: string[];
  // Free text (max 1000 chars) of foods the athlete dislikes (NUTRI-041); null when empty.
  food_aversions?: string | null;
  // Free text (max 1000 chars) of a secondary goal (NUTRI-042); null when empty.
  secondary_goal?: string | null;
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
  // Arrays of closed values (`Profile::DIET_PREFS` / `Profile::ALLERGIES`).
  // The wizard always sends both, empty included, so editing can clear them.
  diet_prefs?: string[];
  allergies?: string[];
  // Omitted when empty on create; an update sends null to clear it.
  food_aversions?: string | null;
  // Omitted when empty on create; an update sends null to clear it.
  secondary_goal?: string | null;
};

// Partial update (PUT). `null` clears the optional body fat.
export type ProfileUpdate = Partial<Omit<ProfileInput, 'body_fat_pct'>> & { body_fat_pct?: number | null };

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

export async function updateProfile(input: ProfileUpdate): Promise<Profile> {
  return request<Profile>('/profiles', { method: 'PUT', body: { profile: input } });
}

// Saves only the meal times (partial update allowed). The backend answers 422
// with a translated `{ error }` on an unknown slot or a time that is not HH:MM,
// and does not regenerate the plans for this change.
export async function updateMealTimes(mealTimes: Partial<MealTimes>): Promise<Profile> {
  return request<Profile>('/profiles', { method: 'PUT', body: { profile: { meal_times: mealTimes } } });
}
