// Settings of the suite, all overridable with environment variables so CI can
// point it to a RAILS_ENV=test server.
export const API_BASE = (process.env.E2E_API_BASE ?? 'http://localhost:5002').replace(/\/$/, '');
export const CLIENT_BASE = (process.env.E2E_CLIENT_BASE ?? 'http://localhost:8091').replace(/\/$/, '');
export const TIME_ZONE = 'Europe/Madrid';
export const PASSWORD = 'e2epass12345';

// One id per run: every account of the run carries it, so reruns never collide
// and nothing of the demo data is touched.
export const RUN_ID = process.env.E2E_RUN_ID ?? `${Date.now().toString(36)}${Math.random().toString(36).slice(2, 5)}`;

export function emailFor(role) {
  return `e2e.${RUN_ID}.${role}@e2e.nutriforma.test`;
}

// Today's date (YYYY-MM-DD) in the browser's zone, the one the app sends to
// the backend (X-Time-Zone) to decide which plan day is "today".
export function todayIso(offsetDays = 0) {
  const date = new Date(Date.now() + offsetDays * 86_400_000);
  return new Intl.DateTimeFormat('en-CA', { timeZone: TIME_ZONE }).format(date);
}
