import { Platform } from 'react-native';
import { getToken, saveToken } from './storage';

// Backend base URL. On web/simulator, localhost works; a real device would
// need the machine's LAN IP (configured later via app config/env).
const DEFAULT_BASE =
  Platform.OS === 'web' ? 'http://localhost:5002' : 'http://localhost:5002';

export const API_BASE = process.env.EXPO_PUBLIC_API_BASE ?? DEFAULT_BASE;

export class ApiError extends Error {
  status: number;
  constructor(status: number, message: string) {
    super(message);
    this.status = status;
  }
}

type RequestOptions = {
  method?: 'GET' | 'POST' | 'PUT' | 'PATCH' | 'DELETE';
  body?: unknown;
  auth?: boolean; // attach the JWT (default true)
};

// Core request helper. Adds JSON headers, the bearer token, and captures a
// refreshed token from the Authorization response header (devise-jwt).
export async function request<T>(path: string, opts: RequestOptions = {}): Promise<T> {
  const { method = 'GET', body, auth = true } = opts;
  const headers: Record<string, string> = { 'Content-Type': 'application/json' };

  if (auth) {
    const token = await getToken();
    if (token) headers.Authorization = token.startsWith('Bearer') ? token : `Bearer ${token}`;
  }

  const res = await fetch(`${API_BASE}/v1${path}`, {
    method,
    headers,
    body: body ? JSON.stringify(body) : undefined,
  });

  // Capture a (re)issued token from register/login.
  const authHeader = res.headers.get('Authorization');
  if (authHeader) await saveToken(authHeader);

  if (res.status === 204) return undefined as T;

  const data = await res.json().catch(() => ({}));
  if (!res.ok) {
    throw new ApiError(res.status, (data as { error?: string }).error ?? 'Error de red');
  }
  return data as T;
}
