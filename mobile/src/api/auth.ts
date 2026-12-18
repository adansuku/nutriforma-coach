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
  // GDPR consent and medical-notice acceptance (NUTRI-034), null until given.
  consented_at?: string | null;
  disclaimer_version?: number | null;
  disclaimer_accepted_at?: string | null;
};

// `invitationCode` registers the user and accepts that client invitation in
// one backend transaction (an invalid code fails with 422, nothing created).
export async function register(
  email: string,
  password: string,
  name: string,
  invitationCode?: string,
): Promise<User> {
  // The sign-up form blocks submit without the privacy consent (NUTRI-034).
  const user = invitationCode
    ? { email, password, name, consent: true, invitation_code: invitationCode }
    : { email, password, name, consent: true };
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

// Asks for the password reset email (NUTRI-033). The answer is the same whether
// or not the email has an account.
export async function requestPasswordReset(email: string): Promise<void> {
  await request<{ message: string }>('/auth/password', {
    method: 'POST',
    auth: false,
    body: { user: { email } },
  });
}

// Sets a new password with the token of that email. It issues no JWT and ends
// every open session of the user: they sign in again.
export async function resetPassword(token: string, password: string): Promise<void> {
  await request<void>('/auth/password', {
    method: 'PUT',
    auth: false,
    body: { user: { reset_password_token: token, password } },
  });
}

// Syncs the medical-notice acceptance stored on the device (NUTRI-035).
export async function saveDisclaimer(acceptance: { version: number; accepted_at: string }): Promise<User> {
  return request<User>('/users/me/disclaimer', { method: 'PUT', body: acceptance });
}
