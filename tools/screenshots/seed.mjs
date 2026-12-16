// Ensures the demo accounts the manual is captured with, through the public
// API only (no direct DB access). Idempotent: re-running it reuses what
// exists. Writes the ids the dynamic screens need to .state.json.
import { writeFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { ACCOUNTS, API_BASE } from './accounts.mjs';

const STATE_FILE = fileURLToPath(new URL('./.state.json', import.meta.url));

// Profile of the demo athlete: trail runner, intermediate, gym, 4 days.
const ATHLETE_PROFILE = {
  age: 34,
  sex: 'female',
  weight: 64,
  height: 168,
  body_fat_pct: 24,
  goal: 'performance',
  sport: 'trail',
  level: 'intermediate',
  days_per_week: 4,
  session_minutes: 60,
  equipment: 'gym',
  diet_prefs: [],
  allergies: [],
};

// Weekly weigh-ins so the progress chart has a trend (oldest first).
const WEIGHINS = [64.8, 64.5, 64.1, 63.9];

async function api(method, path, { token, body } = {}) {
  const headers = { 'Content-Type': 'application/json', Accept: 'application/json' };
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

function expectOk(res, what) {
  if (res.status >= 200 && res.status < 300) return res.json;
  throw new Error(`${what} failed (HTTP ${res.status}): ${JSON.stringify(res.json)}`);
}

// Logs in, or registers the account the first time.
async function ensureAccount({ email, password, name }) {
  const login = await api('POST', '/auth/login', { body: { user: { email, password } } });
  if (login.status === 200 && login.token) return login.token;
  const reg = await api('POST', '/auth/register', { body: { user: { email, password, name } } });
  expectOk(reg, `register ${email}`);
  if (!reg.token) throw new Error(`register ${email}: no token in the Authorization header`);
  console.log(`  created ${email}`);
  return reg.token;
}

async function ensureProfile(token) {
  const res = await api('GET', '/profiles/me', { token });
  if (res.status === 200) return res.json;
  if (res.status !== 404) expectOk(res, 'read profile');
  console.log('  creating profile');
  return expectOk(await api('POST', '/profiles', { token, body: { profile: ATHLETE_PROFILE } }), 'create profile');
}

// Returns the latest plan of a kind, generating the first one if needed.
async function ensurePlan(token, kind) {
  const list = expectOk(await api('GET', `/${kind}`, { token }), `list ${kind}`);
  if (list.length > 0) return expectOk(await api('GET', `/${kind}/${list[0].id}`, { token }), `read ${kind}`);
  console.log(`  generating ${kind}`);
  return expectOk(await api('POST', `/${kind}/generate`, { token, body: {} }), `generate ${kind}`);
}

async function ensureMeasurements(token) {
  const list = expectOk(await api('GET', '/measurements', { token }), 'list measurements');
  if (list.length >= WEIGHINS.length) return;
  console.log('  adding weigh-ins');
  const today = new Date();
  for (const [i, weight] of WEIGHINS.entries()) {
    const date = new Date(today);
    date.setDate(today.getDate() - 7 * (WEIGHINS.length - 1 - i));
    const body = { measurement: { date: date.toISOString().slice(0, 10), weight } };
    expectOk(await api('POST', '/measurements', { token, body }), 'add measurement');
  }
}

export async function seed() {
  const up = await fetch(`${API_BASE}/up`).catch(() => null);
  if (!up || up.status !== 200) {
    throw new Error(`Backend not reachable at ${API_BASE}/up. Start it with: bin/dev up -d`);
  }

  console.log(`Seeding demo athlete ${ACCOUNTS.athlete.email}`);
  const token = await ensureAccount(ACCOUNTS.athlete);
  await ensureProfile(token);
  const training = await ensurePlan(token, 'training-plans');
  const nutrition = await ensurePlan(token, 'nutrition-plans');
  await ensureMeasurements(token);
  const me = expectOk(await api('GET', '/users/me', { token }), 'read user');

  console.log(`Seeding newcomer ${ACCOUNTS.newcomer.email} (no profile, sees onboarding)`);
  const newcomerToken = await ensureAccount(ACCOUNTS.newcomer);
  const newcomerProfile = await api('GET', '/profiles/me', { token: newcomerToken });
  if (newcomerProfile.status === 200) {
    console.warn('  warning: the newcomer already has a profile, the onboarding capture will redirect');
  }

  // Prefer a session with planned exercises: it shows more of the screen.
  const sessions = training.sessions ?? [];
  const session = sessions.find((s) => s.exercises?.length > 0) ?? sessions[0];
  if (!session) throw new Error('The demo training plan has no sessions');
  const state = {
    athleteUserId: me.id,
    trainingPlanId: training.id,
    sessionId: session.id,
    nutritionPlanId: nutrition.id,
  };
  await writeFile(STATE_FILE, `${JSON.stringify(state, null, 2)}\n`);
  return state;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  seed()
    .then((state) => console.log('Seed state:', state))
    .catch((err) => {
      console.error(err.message);
      process.exit(1);
    });
}
