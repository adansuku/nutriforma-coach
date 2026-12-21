import { getProfile } from '@/api/profile';
import { listSports } from '@/api/sports';

/**
 * Name of the athlete's sport as the catalogue spells it («Pádel»), or null.
 * Only words a figure (C18), so it never rejects: a failure means the generic
 * wording, not an error on screen.
 */
export async function loadSportName(): Promise<string | null> {
  try {
    const [profile, sports] = await Promise.all([getProfile(), listSports()]);
    const key = profile?.sport;
    if (!key) return null;

    return sports?.find((sport) => sport.key === key)?.name ?? null;
  } catch {
    return null;
  }
}
