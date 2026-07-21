import { request } from './client';
import { clearToken } from './storage';

export type User = {
  id: string;
  email: string;
  name: string | null;
  subscription: 'free' | 'pro' | 'elite';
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
