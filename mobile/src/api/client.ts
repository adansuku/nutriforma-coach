import { getToken, saveToken } from './storage';
import { API_BASE } from './base-url';

export { API_BASE };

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

/**
 * IANA zone of the device ("Europe/Madrid"), or null when the runtime cannot
 * tell. The backend uses it to know which plan day is "today" (NUTRI-023) and
 * falls back to the app zone when the header is missing or invalid.
 */
export function deviceTimeZone(): string | null {
  try {
    const zone = Intl.DateTimeFormat().resolvedOptions().timeZone;
    return typeof zone === 'string' && zone.length > 0 ? zone : null;
  } catch {
    return null;
  }
}

// Core request helper. Adds JSON headers, the device time zone, the bearer
// token, and captures a refreshed token from the Authorization response header
// (devise-jwt).
export async function request<T>(path: string, opts: RequestOptions = {}): Promise<T> {
  const { method = 'GET', body, auth = true } = opts;
  const headers: Record<string, string> = { 'Content-Type': 'application/json' };
  const timeZone = deviceTimeZone();
  if (timeZone) headers['X-Time-Zone'] = timeZone;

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
