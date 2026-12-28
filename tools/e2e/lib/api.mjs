// Thin client of the public API (/v1). Used for the steps that are too brittle
// to drive through the UI (account creation, profile, library data); the
// cross-stack path itself (coach UI -> client app -> coach UI) stays in the
// browser.
import { API_BASE, TIME_ZONE } from './env.mjs';

export async function api(method, path, { token, body } = {}) {
  const headers = { 'Content-Type': 'application/json', Accept: 'application/json', 'X-Time-Zone': TIME_ZONE };
  if (token) headers.Authorization = token;
  const res = await fetch(`${API_BASE}/v1${path}`, { method, headers, body: body ? JSON.stringify(body) : undefined });
  const text = await res.text();
  let json = null;
  try {
    json = text ? JSON.parse(text) : null;
  } catch {
    json = text;
  }
  return { status: res.status, json, token: res.headers.get('authorization') };
}

export function expectOk(res, what) {
  if (res.status >= 200 && res.status < 300) return res.json;
  throw new Error(`${what} failed (HTTP ${res.status}): ${JSON.stringify(res.json)}`);
}

// Sends the GDPR consent the API requires (NUTRI-034).
export async function register(user) {
  const res = await api('POST', '/auth/register', { body: { user: { consent: true, ...user } } });
  expectOk(res, `register ${user.email}`);
  if (!res.token) throw new Error(`register ${user.email}: no token in the Authorization header`);
  return { token: res.token, user: res.json.user };
}

export async function login(email, password) {
  const res = await api('POST', '/auth/login', { body: { user: { email, password } } });
  expectOk(res, `login ${email}`);
  return { token: res.token, user: res.json.user };
}
