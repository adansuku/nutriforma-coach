import { t } from '@/i18n';
import { getToken, saveToken } from './storage';
import { API_BASE } from './base-url';

export { API_BASE };

/** How long a request may take before it fails as `timeout` (audit T9). */
export const REQUEST_TIMEOUT_MS = 20_000;

/**
 * Why a request failed, so a screen can say what to do (audit T10):
 * - `offline`: fetch never reached the server (no network, DNS, CORS).
 * - `timeout`: no answer within `REQUEST_TIMEOUT_MS`.
 * - `server`: the API answered 5xx.
 * - `http`: any other error status (4xx); `status` tells which.
 */
export type ErrorKind = 'offline' | 'timeout' | 'server' | 'http';

export class ApiError extends Error {
  /** HTTP status; 0 when there was no response (offline, timeout). */
  status: number;
  kind: ErrorKind;
  constructor(status: number, message: string, kind?: ErrorKind) {
    super(message);
    this.status = status;
    this.kind = kind ?? (status >= 500 ? 'server' : 'http');
  }
}

/** Kind of any thrown value; something that is not an ApiError counts as `server`. */
export function errorKind(error: unknown): ErrorKind {
  return error instanceof ApiError ? error.kind : 'server';
}

/** True for an API 404 (the resource does not exist or is not yours). */
export function isNotFound(error: unknown): boolean {
  return error instanceof ApiError && error.status === 404;
}

type RequestOptions = {
  method?: 'GET' | 'POST' | 'PUT' | 'PATCH' | 'DELETE';
  body?: unknown;
  auth?: boolean; // attach the JWT (default true)
  /** Override of `REQUEST_TIMEOUT_MS` (tests, long uploads). */
  timeoutMs?: number;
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
// header (devise-jwt) and turns any failure into a typed ApiError. The timeout
// covers reading the body too (`read`), so a stalled stream also gives up.
async function send<R>(path: string, opts: RequestOptions, read: (res: Response) => Promise<R>): Promise<R> {
  const { method = 'GET', body, auth = true, timeoutMs = REQUEST_TIMEOUT_MS } = opts;
  const headers: Record<string, string> = { 'Content-Type': 'application/json' };
  const timeZone = deviceTimeZone();
  if (timeZone) headers['X-Time-Zone'] = timeZone;

  if (auth) {
    const token = await getToken();
    if (token) headers.Authorization = token.startsWith('Bearer') ? token : `Bearer ${token}`;
  }

  const controller = new AbortController();
  let timedOut = false;
  const timer = setTimeout(() => {
    timedOut = true;
    controller.abort();
  }, timeoutMs);

  try {
    let res: Response;
    try {
      res = await fetch(`${API_BASE}/v1${path}`, {
        method,
        headers,
        body: body ? JSON.stringify(body) : undefined,
        signal: controller.signal,
      });
    } catch {
      throw timedOut
        ? new ApiError(0, t('common.timeoutError'), 'timeout')
        : new ApiError(0, t('common.offlineError'), 'offline');
    }

    // Capture a (re)issued token from register/login.
    const authHeader = res.headers.get('Authorization');
    if (authHeader) await saveToken(authHeader);

    if (!res.ok) {
      // The API never answers 5xx on purpose, so its body (HTML from a proxy,
      // a Rails trace) is not shown: the user gets what to do instead.
      if (res.status >= 500) throw new ApiError(res.status, t('common.serverError'), 'server');
      const data = (await res.json().catch(() => ({}))) as { error?: unknown };
      const apiMessage = typeof data.error === 'string' ? data.error : null;
      throw new ApiError(res.status, apiMessage ?? t('common.requestError'), 'http');
    }

    try {
      const result = await read(res);
      // A reader may swallow the abort (request() maps an unreadable body to
      // {}), so a stalled body would pass as empty data: check the flag too.
      if (timedOut) throw new ApiError(0, t('common.timeoutError'), 'timeout');
      return result;
    } catch (error) {
      if (timedOut) throw new ApiError(0, t('common.timeoutError'), 'timeout');
      throw error;
    }
  } finally {
    clearTimeout(timer);
  }
}

export async function request<T>(path: string, opts: RequestOptions = {}): Promise<T> {
  return send(path, opts, async (res) => {
    if (res.status === 204) return undefined as T;
    return (await res.json().catch(() => ({}))) as T;
  });
}

/** GET of a binary body (a PDF). Errors are still JSON, so they throw ApiError. */
export async function requestBinary(path: string, opts: Pick<RequestOptions, 'timeoutMs'> = {}): Promise<ArrayBuffer> {
  return send(path, opts, (res) => res.arrayBuffer());
}

/**
 * Text to show for a failed action: the API's own message for a 4xx (a
 * validation the user can fix), otherwise what to do for the kind of failure.
 */
export function errorMessage(error: unknown): string {
  if (error instanceof ApiError) return error.message;
  return t('common.serverError');
}
