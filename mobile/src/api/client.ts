import { t } from '@/i18n';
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

// Shared by every request: adds the JSON headers, the device time zone and the
// bearer token, captures a refreshed token from the Authorization response
// header (devise-jwt) and turns an error status into an ApiError.
async function send(path: string, opts: RequestOptions = {}): Promise<Response> {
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

  if (!res.ok) {
    const data = await res.json().catch(() => ({}));
    throw new ApiError(res.status, (data as { error?: string }).error ?? t('common.networkError'));
  }

  return res;
}

export async function request<T>(path: string, opts: RequestOptions = {}): Promise<T> {
  const res = await send(path, opts);
  if (res.status === 204) return undefined as T;

  return (await res.json().catch(() => ({}))) as T;
}

/** GET of a binary body (a PDF). Errors are still JSON, so they throw ApiError. */
export async function requestBinary(path: string): Promise<ArrayBuffer> {
  return (await send(path)).arrayBuffer();
}
