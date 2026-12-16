import { request } from './client';
import { clearToken } from './storage';

export type UserRole = 'athlete' | 'coach';

export type MembershipRole = 'owner' | 'coach' | 'assistant';

/** The user's role inside one organization (mirrors UserSerializer). */
export type UserMembership = {
  id: string;
  organization_id: string;
  organization_name: string;
  role: MembershipRole;
};

export type User = {
  id: string;
  email: string;
  name: string | null;
  role?: UserRole;
  subscription: 'free' | 'pro' | 'elite';
  memberships?: UserMembership[];
  created_at?: string;
};

export async function register(email: string, password: string, name: string): Promise<User> {
  const res = await request<{ user: User }>('/auth/register', {
    method: 'POST',
    auth: false,
    body: { user: { email, password, name } },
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
