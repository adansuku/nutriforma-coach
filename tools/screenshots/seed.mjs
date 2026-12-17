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

// Same zone as the capture browser (capture.mjs): the backend resolves the
// plan's "today" and a new plan's starts_on with it (NUTRI-023).
const TIME_ZONE = 'Europe/Madrid';

async function api(method, path, { token, body } = {}) {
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

// Returns the latest plan of a kind. Generates one when there is none or
// when today is outside its week (period != "current", NUTRI-023): Hoy only
// shows the plan of the current week, so an old plan would capture the
// "Tu semana ha terminado" card instead of the day.
async function ensurePlan(token, kind) {
  const list = expectOk(await api('GET', `/${kind}`, { token }), `list ${kind}`);
  if (list.length > 0) {
    const plan = expectOk(await api('GET', `/${kind}/${list[0].id}`, { token }), `read ${kind}`);
    if (plan.period === 'current') return plan;
    console.log(`  latest ${kind} is ${plan.period}, generating this week's`);
  } else {
    console.log(`  generating ${kind}`);
  }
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

// Marks part of the plan as done so the manual shows the check states
// (NUTRI-024). The completion endpoints are idempotent PUTs, so re-running
// the seed never duplicates anything.
//   - Captured session: the first exercises done, so "Ahora" and the
//     "Siguiente: …" footer show on the next pending one.
//   - Another session marked done by hand: the check-in shows "Has marcado 1".
//   - The first two meals of today: "X de Y kcal" in Hoy and Comida del día.
async function ensureCompletions(token, training, nutrition, session) {
  const exercises = session.exercises ?? [];
  const toMark = exercises.slice(0, exercises.length >= 4 ? 2 : Math.min(1, exercises.length - 1));
  for (const item of toMark) {
    expectOk(await api('PUT', `/session-exercises/${item.session_exercise_id}/completion`, { token }), 'mark exercise');
  }
  const other = (training.sessions ?? []).find((s) => s.id !== session.id);
  if (other) expectOk(await api('PUT', `/sessions/${other.id}/completion`, { token }), 'mark session');

  // The plan day of today comes from the backend (NUTRI-023).
  const day = nutrition.today_day;
  const meals = (nutrition.meals ?? []).filter((m) => m.day === day).slice(0, 2);
  for (const meal of meals) {
    expectOk(await api('PUT', `/meals/${meal.id}/completion`, { token }), 'mark meal');
  }
}

// Logs in, or registers through the given extra fields (role, organization
// name, invitation token). Returns the token and the user JSON.
async function ensureLogin({ email, password, name }, registerExtra = null) {
  const login = await api('POST', '/auth/login', { body: { user: { email, password } } });
  if (login.status === 200 && login.token) return { token: login.token, user: login.json.user, created: false };
  if (!registerExtra) return null;
  const reg = await api('POST', '/auth/register', { body: { user: { email, password, name, ...registerExtra } } });
  expectOk(reg, `register ${email}`);
  if (!reg.token) throw new Error(`register ${email}: no token in the Authorization header`);
  console.log(`  created ${email}`);
  return { token: reg.token, user: reg.json.user, created: true };
}

async function pendingInvitation(token, orgId, email) {
  const list = expectOk(await api('GET', `/organizations/${orgId}/invitations`, { token }), 'list invitations');
  return list.find((i) => i.email === email);
}

async function ensureInvitation(token, orgId, email, role) {
  const existing = await pendingInvitation(token, orgId, email);
  if (existing) return existing;
  console.log(`  inviting ${email} as ${role}`);
  const body = { invitation: { email, role } };
  return expectOk(await api('POST', `/organizations/${orgId}/invitations`, { token, body }), 'create invitation');
}

// Coach platform (NUTRI-043), through the public API only:
//   - the coach registers with role "coach" and owns an organization;
//   - the assistant joins it through an invitation (registering with the
//     token the first time, or accepting it if the account already exists);
//   - one more invitation stays pending, so the organization page shows it.
async function ensureCoachOrganization() {
  const { coach, assistant, invitee } = ACCOUNTS;
  const owner = await ensureLogin(coach, { role: 'coach', organization_name: coach.organizationName });
  const membership = (owner.user.memberships ?? []).find((m) => m.role === 'owner');
  if (!membership) throw new Error(`${coach.email} owns no organization (an old account without role coach?)`);
  const orgId = membership.organization_id;

  const members = expectOk(await api('GET', `/organizations/${orgId}/memberships`, { token: owner.token }), 'list members');
  if (!members.some((m) => m.user.email === assistant.email)) {
    const invitation = await ensureInvitation(owner.token, orgId, assistant.email, 'assistant');
    const joined = await ensureLogin(assistant, { invitation_token: invitation.token });
    if (!joined.created) {
      expectOk(await api('POST', `/invitations/${invitation.token}/accept`, { token: joined.token }), 'accept invitation');
      console.log(`  ${assistant.email} accepted the invitation`);
    }
  }
  await ensureInvitation(owner.token, orgId, invitee.email, 'coach');
  return { organizationId: orgId, coachUserId: owner.user.id, ownerToken: owner.token };
}

// Open (invited, not expired) client invitation of the organization for an
// email, or code-only when email is null.
async function openClientInvitation(token, orgId, email) {
  const list = expectOk(await api('GET', `/organizations/${orgId}/clients?status=invited`, { token }), 'list client invitations');
  return list.find((link) => (link.email ?? null) === email && !link.expired);
}

async function ensureClientInvitation(token, orgId, email = null) {
  const existing = await openClientInvitation(token, orgId, email);
  if (existing) return existing;
  console.log(`  inviting a client ${email ?? '(code only)'}`);
  const body = email ? { email } : {};
  return expectOk(await api('POST', `/organizations/${orgId}/clients`, { token, body }), 'create client invitation');
}

// Coach <-> client link (NUTRI-044), through the public API only:
//   - the coached client registers with a code-only invitation of the coach
//     (or accepts a new one if the account exists but has no coach) and
//     fills the profile, so the app shows the linked coach card and the
//     "your coach prepares your plan" state (no plans are generated);
//   - one invitation addressed to the demo athlete stays pending: she sees it
//     in «Tu entrenador» but never accepts it (her plans stay automatic);
//   - one more code-only invitation stays open for the /join/<code> capture.
// Runs the coached client first: the code it registers with is used up.
async function ensureCoachClients(ownerToken, orgId) {
  const { coached, athlete } = ACCOUNTS;
  let client = await ensureLogin(coached);
  if (!client) {
    const invitation = await ensureClientInvitation(ownerToken, orgId);
    client = await ensureLogin(coached, { invitation_code: invitation.code });
  } else if (!client.user.coach) {
    const invitation = await ensureClientInvitation(ownerToken, orgId);
    expectOk(await api('POST', `/client-invitations/${invitation.code}/accept`, { token: client.token }), 'accept client invitation');
    console.log(`  ${coached.email} accepted a client invitation`);
  }
  await ensureProfile(client.token);

  await ensureClientInvitation(ownerToken, orgId, athlete.email);
  const open = await ensureClientInvitation(ownerToken, orgId);
  return { clientInvitationCode: open.code };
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
  await ensureCompletions(token, training, nutrition, session);

  console.log(`Seeding coach organization of ${ACCOUNTS.coach.email}`);
  const { organizationId, coachUserId, ownerToken } = await ensureCoachOrganization();

  console.log(`Seeding the clients of ${ACCOUNTS.coach.email}`);
  const { clientInvitationCode } = await ensureCoachClients(ownerToken, organizationId);

  const state = {
    athleteUserId: me.id,
    trainingPlanId: training.id,
    sessionId: session.id,
    nutritionPlanId: nutrition.id,
    organizationId,
    coachUserId,
    clientInvitationCode,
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
