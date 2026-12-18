import { saveDisclaimer, type User } from '@/api/auth';
import { getItem, removeItem, saveItem } from '@/api/storage';

// Bump when the disclaimer text changes materially: everyone accepts again.
export const DISCLAIMER_VERSION = 1;

// Legal pages are configurable per environment; the defaults are placeholders
// until the final texts are published (the legal drafting is out of scope).
export const LEGAL_URLS = {
  terms: process.env.EXPO_PUBLIC_TERMS_URL || 'https://nutriforma.app/terms',
  privacy: process.env.EXPO_PUBLIC_PRIVACY_URL || 'https://nutriforma.app/privacy',
};

export type Acceptance = { version: number; accepted_at: string };

// Stored per account so a shared device asks each user. The backend keeps the
// record too (NUTRI-034): it is pushed when accepted and, for acceptances made
// before that or while offline, synced after sign-in (`syncAcceptance`).
const key = (userId: string) => `nutriforma.disclaimer.${userId}`;

export async function loadAcceptance(userId: string): Promise<Acceptance | null> {
  try {
    const raw = await getItem(key(userId));
    if (!raw) return null;
    const parsed = JSON.parse(raw) as Acceptance;

    return parsed.version === DISCLAIMER_VERSION ? parsed : null;
  } catch {
    return null;
  }
}

export async function saveAcceptance(userId: string, now: Date = new Date()): Promise<Acceptance> {
  const acceptance = { version: DISCLAIMER_VERSION, accepted_at: now.toISOString() };
  await saveItem(key(userId), JSON.stringify(acceptance));
  // Best effort: the local record is enough to continue, the sync retries later.
  try {
    await saveDisclaimer(acceptance);
  } catch {
    // Offline or backend down: syncAcceptance retries after the next sign-in.
  }

  return acceptance;
}

export async function clearAcceptance(userId: string): Promise<void> {
  try {
    await removeItem(key(userId));
  } catch {
    // Nothing to clean up on a device that cannot read it.
  }
}

// Pushes the local acceptance when the backend has none, or only one of an
// older version of the text. Returns the refreshed
// user, or null when nothing was pushed (never throws).
export async function syncAcceptance(user: User): Promise<User | null> {
  if (user.disclaimer_accepted_at && (user.disclaimer_version ?? 0) >= DISCLAIMER_VERSION) return null;
  try {
    const local = await loadAcceptance(String(user.id));
    return local ? await saveDisclaimer(local) : null;
  } catch {
    return null;
  }
}
