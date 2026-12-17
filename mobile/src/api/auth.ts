import type { CoachLink } from './coach';
import { request } from './client';
import { clearToken } from './storage';

export type UserRole = 'athlete' | 'coach';

// Mirrors UserSerializer. Its `memberships` list (coach platform) is left out
// on purpose: the app is athlete-only and coaches work in the web /admin, so
// only `role` is read, to send a coach account to the web-panel notice.
export type User = {
  id: string;
  email: string;
  name: string | null;
  role?: UserRole;
  subscription: 'free' | 'pro' | 'elite';
  // Active coach link (NUTRI-044). Optional so older payloads still parse.
  coach?: CoachLink | null;
  created_at?: string;
};

// `invitationCode` registers the user and accepts that client invitation in
// one backend transaction (an invalid code fails with 422, nothing created).
export async function register(
  email: string,
  password: string,
  name: string,
  invitationCode?: string,
): Promise<User> {
  const user = invitationCode
    ? { email, password, name, invitation_code: invitationCode }
    : { email, password, name };
  const res = await request<{ user: User }>('/auth/register', {
    method: 'POST',
    auth: false,
    body: { user },
  });
  return res.user;
}

export async function login(email: string, password: string): Promise<User> {
  const res = await request<{ user: User }>('/auth/login', {
    method: 'POST',
    auth: false,
    body: { user: { email, password } },
  });
  return res.user;
}

export async function me(): Promise<User> {
  return request<User>('/users/me');
}

export async function logout(): Promise<void> {
  try {
    await request<void>('/auth/logout', { method: 'DELETE' });
  } finally {
    await clearToken();
  }
}
