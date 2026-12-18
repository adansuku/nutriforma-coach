import { getItem, saveItem } from '@/api/storage';

// Bump when the disclaimer text changes materially: everyone accepts again.
export const DISCLAIMER_VERSION = 1;

// Legal pages are configurable per environment; the defaults are placeholders
// until the final texts are published (the legal drafting is out of scope).
export const LEGAL_URLS = {
  terms: process.env.EXPO_PUBLIC_TERMS_URL || 'https://nutriforma.app/terms',
  privacy: process.env.EXPO_PUBLIC_PRIVACY_URL || 'https://nutriforma.app/privacy',
};

export type Acceptance = { version: number; accepted_at: string };

// Stored per account so a shared device asks each user. Kept locally until the
// GDPR consent record of NUTRI-034 exists on the backend; that ticket syncs it.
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

  return acceptance;
}
