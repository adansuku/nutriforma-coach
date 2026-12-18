// Ensures the demo accounts the manual is captured with, through the public
// API only (no direct DB access). Idempotent: re-running it reuses what
// exists. Writes the ids the dynamic screens need to .state.json.
import { readFile, writeFile } from 'node:fs/promises';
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
  food_aversions: 'No me gusta la coliflor ni el pepino.\nEl pescado, solo crudo.',
  secondary_goal: 'Mejorar mi movilidad y correr un 10K en otoño.',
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
  const reg = await api('POST', '/auth/register', { body: { user: { email, password, name, consent: true } } });
  expectOk(reg, `register ${email}`);
  if (!reg.token) throw new Error(`register ${email}: no token in the Authorization header`);
  console.log(`  created ${email}`);
  return reg.token;
}

async function ensureProfile(token) {
  const res = await api('GET', '/profiles/me', { token });
  if (res.status === 200) {
    // Profiles seeded before NUTRI-041 / NUTRI-042 miss these free-text fields.
    // Neither regenerates the plans.
    const missing = ['food_aversions', 'secondary_goal'].filter((key) => !res.json[key]);
    if (missing.length === 0) return res.json;
    console.log(`  adding ${missing.join(', ')} to the profile`);
    const body = { profile: Object.fromEntries(missing.map((key) => [key, ATHLETE_PROFILE[key]])) };
    return expectOk(await api('PUT', '/profiles', { token, body }), 'add free-text profile fields');
  }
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

async function ensureMeasurements(token, weighins = WEIGHINS) {
  const list = expectOk(await api('GET', '/measurements', { token }), 'list measurements');
  if (list.length >= weighins.length) return;
  console.log('  adding weigh-ins');
  const today = new Date();
  for (const [i, weight] of weighins.entries()) {
    const date = new Date(today);
    date.setDate(today.getDate() - 7 * (weighins.length - 1 - i));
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
  const reg = await api('POST', '/auth/register', { body: { user: { email, password, name, consent: true, ...registerExtra } } });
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
//   - one more invitation stays pending, so the organization page shows it
//     (its link is the «no account yet» invitation page, NUTRI-100);
//   - another one stays pending for the newcomer, who has an account and
//     never accepts it (the «write your password» invitation page).
async function ensureCoachOrganization() {
  const { coach, assistant, coachMember, invitee, newcomer } = ACCOUNTS;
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
  // A second coach (NUTRI-101): the coach select needs two owner/coach members.
  if (!members.some((m) => m.user.email === coachMember.email)) {
    const invitation = await ensureInvitation(owner.token, orgId, coachMember.email, 'coach');
    const joined = await ensureLogin(coachMember, { invitation_token: invitation.token });
    if (!joined.created) {
      expectOk(await api('POST', `/invitations/${invitation.token}/accept`, { token: joined.token }), 'accept invitation');
      console.log(`  ${coachMember.email} accepted the invitation`);
    }
  }
  const assistantUserId = members.find((m) => m.user.email === assistant.email)?.user.id
    ?? expectOk(await api('GET', `/organizations/${orgId}/memberships`, { token: owner.token }), 'list members')
      .find((m) => m.user.email === assistant.email).user.id;
  const newAccount = await ensureInvitation(owner.token, orgId, invitee.email, 'coach');
  const existingAccount = await ensureInvitation(owner.token, orgId, newcomer.email, 'assistant');
  return {
    organizationId: orgId,
    coachUserId: owner.user.id,
    assistantUserId,
    ownerToken: owner.token,
    memberInvitationToken: newAccount.token,
    accountInvitationToken: existingAccount.token,
  };
}

// Open (invited, not expired) client invitation of the organization for an
// email, or code-only when email is null. The oldest one (the list comes
// newest first), so the code the captures show stays the same across runs.
async function openClientInvitation(token, orgId, email) {
  const list = expectOk(await api('GET', `/organizations/${orgId}/clients?status=invited`, { token }), 'list client invitations');
  return list.findLast((link) => (link.email ?? null) === email && !link.expired);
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
async function ensureCoachClients(ownerToken, orgId, assistantUserId, previousState) {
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

  // Someone may have accepted it by hand in this dev DB: then there is no
  // pending one to show and the link is left as it is.
  const everyClient = expectOk(await api('GET', `/organizations/${orgId}/clients?status=active`, { token: ownerToken }), 'list clients');
  let athleteInvitation = null;
  if (everyClient.some((l) => l.client?.email === athlete.email)) {
    console.warn(`  warning: ${athlete.email} is already a client: «entrenador-ficha-invitado» and «cliente-entrenador-codigo» cannot show the pending invitation`);
  } else {
    athleteInvitation = await ensureClientInvitation(ownerToken, orgId, athlete.email);
  }
  const open = await ensureClientInvitation(ownerToken, orgId);
  await revokeSurplusCodeInvitations(ownerToken, orgId, open.id);

  const active = expectOk(await api('GET', `/organizations/${orgId}/clients?status=active`, { token: ownerToken }), 'list clients');
  const link = active.find((l) => l.client?.email === coached.email);
  if (!link) throw new Error(`${coached.email} is not an active client of ${ACCOUNTS.coach.email}`);
  // NUTRI-101: the assistant gets the coached client assigned (idempotent PUT),
  // so Diego's Inicio and client file show data and Marta's «Equipo» lists him.
  expectOk(
    await api('PUT', `/organizations/${orgId}/clients/${link.id}/assistants/${assistantUserId}`, { token: ownerToken }),
    'assign the assistant',
  );
  const injuryCreatedOn = await ensureCoachedClientData(client.token, previousState);

  return { clientInvitationCode: open.code, coachedClientLinkId: link.id, coachedClientUserId: link.client.id, invitedClientLinkId: athleteInvitation?.id ?? previousState.invitedClientLinkId, injuryCreatedOn };
}

// The «Invitar cliente» capture creates a code-only invitation on every run.
// Revokes (archives) every code-only invitation of the demo organization but
// the one kept for the /join/<code> capture, so they never pile up in the
// coach panel. Only touches the demo organization the tool owns.
async function revokeSurplusCodeInvitations(token, orgId, keepId) {
  const list = expectOk(await api('GET', `/organizations/${orgId}/clients?status=invited`, { token }), 'list client invitations');
  const surplus = list.filter((link) => !link.email && link.id !== keepId);
  for (const link of surplus) {
    expectOk(await api('POST', `/organizations/${orgId}/clients/${link.id}/archive`, { token }), 'revoke client invitation');
  }
  if (surplus.length) console.log(`  revoked ${surplus.length} surplus code-only invitation(s)`);
}

// Today in the capture zone, and shifted by whole days (YYYY-MM-DD).
function isoToday() {
  return new Intl.DateTimeFormat('en-CA', { timeZone: TIME_ZONE }).format(new Date());
}

function shiftDate(iso, days) {
  const date = new Date(`${iso}T12:00:00Z`);
  date.setUTCDate(date.getUTCDate() + days);
  return date.toISOString().slice(0, 10);
}

// Weekly weigh-ins of the coached client (oldest first).
const COACHED_WEIGHINS = [82.4, 81.9, 81.6, 81.1];

// Check-in answers of the coached client, oldest first.
const COACHED_CHECKINS = [
  { weight: 81.9, energy: 3, hunger: 3, sleep: 3, adherence: 3, workouts_done: 2, performance: 3 },
  { weight: 81.6, energy: 4, hunger: 3, sleep: 4, adherence: 4, workouts_done: 3, performance: 4 },
  { weight: 81.1, energy: 4, hunger: 2, sleep: 4, adherence: 5, workouts_done: 4, performance: 4 },
];

// What the coach panel (NUTRI-050) shows of the coached client, through the
// public API only. Fresh on every run, because Inicio only lists recent
// things (provisional windows, docs/03-api §14):
//   - weigh-ins and an active goal (half marathon in 16 weeks);
//   - check-ins: a short history, plus one dated yesterday whenever none
//     is dated in the last 7 days (Inicio's «Check-ins por revisar»);
//   - a knee injury, created again (the tool's own demo row) whenever it is
//     no longer «new» (created 7 or more days ago), so Inicio shows the
//     alert. The API does not return an injury's creation date, so the seed
//     remembers the day it created it in .state.json (`injuryCreatedOn`).
// The coach dashboard API is gone (NUTRI-074), so the windows are checked
// here with the same provisional defaults as the panel (7 days).
// No plans: the client app captures (cliente-hoy-entrenador) show the
// «Tu entrenador prepara tu plan» state, which a plan would replace.
// Returns the day the demo injury was created.
const RECENT_DAYS = 7;

async function ensureCoachedClientData(clientToken, previousState) {
  const today = isoToday();
  await ensureMeasurements(clientToken, COACHED_WEIGHINS);

  const goals = expectOk(await api('GET', '/profiles/goals', { token: clientToken }), 'list goals');
  if (!goals.some((g) => g.status === 'active')) {
    console.log('  adding a goal to the coached client');
    const body = { goal: { event_type: 'half_marathon', target_date: shiftDate(today, 7 * 16), status: 'active' } };
    expectOk(await api('POST', '/profiles/goals', { token: clientToken, body }), 'create goal');
  }

  const checkins = expectOk(await api('GET', '/checkins', { token: clientToken }), 'list check-ins');
  let week = checkins.reduce((max, c) => Math.max(max, c.week ?? 0), 0);
  if (checkins.length === 0) {
    console.log('  adding check-ins to the coached client');
    for (const [i, answers] of COACHED_CHECKINS.slice(0, -1).entries()) {
      week += 1;
      const body = { checkin: { ...answers, week, date: shiftDate(today, -7 * (COACHED_CHECKINS.length - 1 - i) - 1) } };
      expectOk(await api('POST', '/checkins', { token: clientToken, body }), 'create check-in');
    }
  }

  const recentFrom = shiftDate(today, -(RECENT_DAYS - 1));
  if (!checkins.some((c) => c.date >= recentFrom)) {
    console.log('  adding a recent check-in to the coached client');
    week += 1;
    const body = { checkin: { ...COACHED_CHECKINS.at(-1), week, date: shiftDate(today, -1) } };
    expectOk(await api('POST', '/checkins', { token: clientToken, body }), 'create check-in');
  }

  const injuries = expectOk(await api('GET', '/profiles/injuries', { token: clientToken }), 'list injuries');
  const demoInjuries = injuries.filter((i) => i.area === 'rodilla');
  const createdOn = previousState.injuryCreatedOn;
  if (demoInjuries.length === 1 && createdOn && createdOn >= recentFrom) return createdOn;
  for (const injury of demoInjuries) {
    expectOk(await api('DELETE', `/profiles/injuries/${injury.id}`, { token: clientToken }), 'delete old demo injury');
  }
  console.log('  adding a new injury to the coached client');
  const body = { injury: { area: 'rodilla', note: 'Molestia al bajar cuestas' } };
  expectOk(await api('POST', '/profiles/injuries', { token: clientToken, body }), 'create injury');
  return today;
}

// Own exercise of the demo organization (NUTRI-051), next to the global
// catalog in «Biblioteca». No image: the list shows its initials tile. Its
// name sorts first, so the top of the list (the capture) shows it.
const OWN_EXERCISE = {
  name: 'Bajada excéntrica a cajón',
  type: 'strength',
  sport: 'trail',
  muscle_group: 'legs',
  equipment: 'gym',
  level: 'intermediate',
  metrics: ['sets', 'reps', 'rpe'],
  instructions: [
    'Sube al cajón y apoya todo el pie.',
    'Saca una pierna al frente y baja despacio, en unos 3 segundos.',
    'Toca el suelo con el talón, sin dejarte caer.',
    'Vuelve arriba y repite. Después, cambia de pierna.',
  ].join('\n'),
  status: 'published',
};

// Global exercises the coach marks as favourites (the star in «Biblioteca»).
const FAVORITE_EXERCISES = ['Carrera continua', 'Trail suave', 'Movilidad de cadera'];

// Saved training sessions of the demo organization (trail). `exercise` is a
// library exercise name; `own: true` means the own exercise above. The rest
// of each row is the prescription sent as is (§12). «Movilidad» stays a
// draft so the lists show the «Borrador» chip; the rest are published.
const SESSION_BLOCKS = [
  {
    name: 'Fuerza A',
    session_type: 'strength',
    tags: ['fuerza', 'pierna'],
    description: 'Fuerza de pierna y core para la montaña. Calienta 10 minutos antes.',
    exercises: [
      { exercise: 'Sentadilla con barra (intermedio)', sets: 4, reps: '6', intensity: '75 % 1RM', metrics: { rpe: 8 } },
      { own: true, sets: 3, reps: '10', metrics: { rpe: 7 }, notes: 'Por pierna. Baja controlando, sin rebote.' },
      { exercise: 'Remo con barra (intermedio)', sets: 3, reps: '8-10', metrics: { rpe: 7 } },
      { exercise: 'Plancha (intermedio)', sets: 3, reps: '45 s' },
    ],
  },
  {
    name: 'Carrera suave',
    session_type: 'run',
    tags: ['base'],
    exercises: [{ exercise: 'Trail suave', duration_seconds: 45 * 60, intensity: 'Conversacional', metrics: { heart_rate_zone: 'Z2' } }],
  },
  {
    name: 'Movilidad',
    session_type: 'mobility',
    status: 'draft',
    tags: ['recuperación'],
    exercises: [
      { exercise: 'Movilidad de cadera', duration_seconds: 10 * 60 },
      { exercise: 'Estiramientos post-entreno', duration_seconds: 15 * 60 },
    ],
  },
  {
    name: 'Tirada larga',
    session_type: 'long_run',
    tags: ['base', 'montaña'],
    exercises: [
      {
        exercise: 'Trail suave',
        duration_seconds: 90 * 60,
        distance_m: 15000,
        metrics: { elevation_gain_m: 600, heart_rate_zone: 'Z2' },
        notes: 'Camina las subidas más duras. Prueba la nutrición de carrera.',
      },
    ],
  },
];

// The week places the four sessions (Mon, Tue, Thu, Sat) and the program
// repeats that week four times (day offsets 0, 7, 14, 21).
const WEEK_BLOCK = {
  name: 'Semana base',
  slots: [
    ['Fuerza A', 0],
    ['Carrera suave', 1],
    ['Movilidad', 3],
    ['Tirada larga', 5],
  ],
};
const PROGRAM_BLOCK = { name: 'Bloque 4 semanas', week: 'Semana base', repeat: 4 };

// Exercise library and training blocks of the demo organization (NUTRI-051),
// through the public API only (§11, §12). Idempotent: every item is looked
// up by name first and only created when missing, so a block the manual
// shows keeps its id (and its content) across runs.
async function ensureCoachBlocks(token, orgId) {
  const libraryPath = `/organizations/${orgId}/library/exercises`;
  const library = expectOk(await api('GET', libraryPath, { token }), 'list library exercises');
  const byName = (name) => {
    const found = library.find((e) => e.name === name);
    if (!found) throw new Error(`Exercise «${name}» is not in the library of the demo organization`);
    return found;
  };

  let own = library.find((e) => e.name === OWN_EXERCISE.name && e.origin === 'organization');
  if (!own) {
    console.log(`  creating the own exercise «${OWN_EXERCISE.name}»`);
    own = expectOk(await api('POST', libraryPath, { token, body: { item: OWN_EXERCISE } }), 'create own exercise');
  } else if (own.instructions !== OWN_EXERCISE.instructions) {
    // Accounts seeded before NUTRI-026 have the exercise without its steps.
    const body = { item: { instructions: OWN_EXERCISE.instructions } };
    own = expectOk(await api('PATCH', `${libraryPath}/${own.id}`, { token, body }), 'add exercise instructions');
  }
  for (const name of FAVORITE_EXERCISES) {
    const exercise = byName(name);
    if (!exercise.favorite) expectOk(await api('PUT', `${libraryPath}/${exercise.id}/favorite`, { token }), 'mark favourite');
  }

  const blocksPath = `/organizations/${orgId}/blocks`;
  const existing = expectOk(await api('GET', `${blocksPath}?kind=training_session,training_week,training_program`, { token }), 'list blocks');
  async function ensureBlock(kind, name, body) {
    const found = existing.find((b) => b.kind === kind && b.name === name);
    if (found) return found;
    console.log(`  creating the block «${name}»`);
    const block = { kind, name, sport: 'trail', status: 'published', ...body };
    return expectOk(await api('POST', blocksPath, { token, body: { block } }), `create block ${name}`);
  }

  const sessions = {};
  for (const { name, exercises, ...rest } of SESSION_BLOCKS) {
    const rows = exercises.map(({ exercise, own: isOwn, ...row }) => ({ exercise_id: isOwn ? own.id : byName(exercise).id, ...row }));
    sessions[name] = await ensureBlock('training_session', name, { ...rest, exercises: rows });
  }
  const weekSlots = WEEK_BLOCK.slots.map(([session, day]) => ({ child_block_id: sessions[session].id, day_offset: day }));
  const week = await ensureBlock('training_week', WEEK_BLOCK.name, { tags: ['base'], slots: weekSlots });
  const programSlots = Array.from({ length: PROGRAM_BLOCK.repeat }, (_, i) => ({ child_block_id: week.id, day_offset: 7 * i }));
  const program = await ensureBlock('training_program', PROGRAM_BLOCK.name, { tags: ['base'], slots: programSlots });

  return { runBlockId: sessions['Carrera suave'].id, sessionBlockId: sessions['Fuerza A'].id, weekBlockId: week.id, programBlockId: program.id };
}

// Own recipe of the demo organization (NUTRI-052), built from global foods
// (`food` is a food name of the library, `quantity_g` grams for the whole
// recipe). Its macros are computed by the backend. Tagged as a breakfast
// (franja) so the list shows the chip; it has no photo, so the list shows
// its initials tile.
const OWN_RECIPE = {
  name: 'Avena nocturna con kéfir y arándanos',
  base_servings: 1,
  instructions: 'Mezcla la avena, la chía y el kéfir la noche antes. Por la mañana, añade los arándanos y la miel.',
  tags: ['vegetarian', 'breakfast', 'fermented'],
  status: 'published',
  foods: [
    { food: 'Avena (copos)', quantity_g: 60 },
    { food: 'Kéfir', quantity_g: 200 },
    { food: 'Arándanos', quantity_g: 80, note: 'frescos o congelados' },
    { food: 'Semillas de chía', quantity_g: 10 },
    { food: 'Miel', quantity_g: 10 },
  ],
};

// Global recipe the read-only capture opens (no «Editar», «Duplicar para
// editar» instead).
const GLOBAL_RECIPE = 'Pollo con arroz y brócoli';

// Saved nutrition blocks of the demo organization (NUTRI-052). `recipe` is a
// library recipe name; `own: true` means the own recipe above. Rows are sent
// as is (§12). Global recipes carry no franja tag, so they fit every franja.
const MEAL_BLOCK = {
  name: 'Desayuno de tirada larga',
  tags: ['trail'],
  description: 'Antes de una tirada larga: hidratos fáciles y algo de proteína.',
  recipes: [
    { own: true, servings: 1, meal_type: 'breakfast' },
    { recipe: 'Tostada de aguacate y huevo', servings: 0.5, meal_type: 'breakfast', notes: 'Media tostada si entrenas en menos de 2 horas.' },
  ],
};
// The day misses its target a little (kcal ~8 % below: «Cerca»; protein
// further: «Lejos»), so the capture shows the deviation chips.
const DAY_BLOCKS = [
  {
    name: 'Día de entreno',
    tags: ['trail'],
    target: { kcal: 2000, protein: 140 },
    recipes: [
      { own: true, servings: 1, meal_type: 'breakfast', time: '08:00' },
      { recipe: 'Pollo con arroz y brócoli', servings: 1.5, meal_type: 'lunch', time: '14:00' },
      { recipe: 'Merluza con patata y verduras', servings: 1, meal_type: 'dinner', time: '21:00' },
      { recipe: 'Yogur con frutos rojos y almendras', servings: 1, meal_type: 'snack', time: '17:30' },
    ],
  },
  {
    name: 'Día de descanso',
    tags: ['recuperación'],
    target: { kcal: 1700 },
    recipes: [
      { recipe: 'Tostada de miso y aguacate', servings: 1, meal_type: 'breakfast', time: '09:00' },
      { recipe: 'Lentejas estofadas con verduras', servings: 1, meal_type: 'lunch', time: '14:00' },
      { recipe: 'Tortilla de espinacas', servings: 1.5, meal_type: 'dinner', time: '21:00' },
    ],
  },
];
// The week: «Día de entreno» Monday to Friday, «Día de descanso» at the
// weekend (day offsets 0-6).
const NUTRITION_WEEK_BLOCK = {
  name: 'Semana de dieta base',
  tags: ['base'],
  target: { kcal: 1900 },
  slots: [
    ['Día de entreno', [0, 1, 2, 3, 4]],
    ['Día de descanso', [5, 6]],
  ],
};

// Coach review of check-ins (NUTRI-061). Only a check-in sent while the link
// is active gets a review, so:
//   - the coached client always has a pending one (panel inbox, review page
//     and «your coach will review it» in the app);
//   - the planned client has one the coach modified, with a comment. There is
//     no API for the coach's decision: it is sent through the /admin form, as
//     the coach would. Done once; later runs find it decided.
const REVIEW_COMMENT = 'Buena semana. Bajamos un poco el volumen para que llegues fresca a la tirada del domingo.';
const PLANNED_CHECKIN = { weight: 58.4, energy: 3, hunger: 3, sleep: 2, adherence: 4, workouts_done: 3, performance: 3 };

async function latestCheckin(token) {
  return expectOk(await api('GET', '/checkins', { token }), 'list check-ins')[0];
}

async function sendCheckin(token, answers) {
  const list = expectOk(await api('GET', '/checkins', { token }), 'list check-ins');
  const week = list.reduce((max, c) => Math.max(max, c.week ?? 0), 0) + 1;
  const body = { checkin: { ...answers, week, date: shiftDate(isoToday(), -1) } };
  expectOk(await api('POST', '/checkins', { token, body }), 'create check-in');
}

// Signed-in session of the /admin web (cookie jar + CSRF token).
async function webSession({ email, password }) {
  const jar = new Map();
  async function request(path, form) {
    const res = await fetch(`${API_BASE}${path}`, {
      method: form ? 'POST' : 'GET',
      redirect: 'manual',
      headers: { Accept: 'text/html', Cookie: [...jar].map(([k, v]) => `${k}=${v}`).join('; ') },
      body: form ? new URLSearchParams(form) : undefined,
    });
    for (const cookie of res.headers.getSetCookie()) {
      const [pair] = cookie.split(';');
      jar.set(pair.slice(0, pair.indexOf('=')), pair.slice(pair.indexOf('=') + 1));
    }
    if (res.status >= 400) throw new Error(`${form ? 'POST' : 'GET'} ${path} failed (HTTP ${res.status})`);
    return res.text();
  }
  const token = (html) => html.match(/name="csrf-token" content="([^"]+)"/)[1];
  const signIn = await request('/admin/sign_in');
  await request('/admin/sign_in', { authenticity_token: token(signIn), 'admin[email]': email, 'admin[password]': password });
  return { get: (path) => request(path), patch: async (page, path, form) => request(path, { _method: 'patch', authenticity_token: token(page), ...form }) };
}

// Id of the review of a client in one of the inbox lists («pending», «recent»).
function inboxReviewId(html, list, name) {
  const section = html.split(`id="checkins-${list}"`)[1]?.split('</section>')[0] ?? '';
  const row = section.split('<li').find((item) => item.includes(name));
  return row?.match(/\/admin\/panel\/checkins\/([0-9a-f-]{36})/)?.[1];
}

async function ensureCheckinReviews() {
  const { coach, coached, planned } = ACCOUNTS;
  const pendingClient = await ensureLogin(coached);
  if ((await latestCheckin(pendingClient.token))?.review?.status !== 'proposed') {
    console.log('  adding a check-in pending review to the coached client');
    await sendCheckin(pendingClient.token, COACHED_CHECKINS.at(-1));
  }

  const decidedClient = await ensureLogin(planned);
  const status = (await latestCheckin(decidedClient.token))?.review?.status;
  if (status !== 'proposed' && status !== 'modified') {
    console.log('  adding a check-in to the planned client');
    await sendCheckin(decidedClient.token, PLANNED_CHECKIN);
  }

  const web = await webSession(coach);
  let inbox = await web.get('/admin/panel/checkins');
  if (status !== 'modified') {
    const id = inboxReviewId(inbox, 'pending', planned.name);
    if (!id) throw new Error(`No pending review of ${planned.name} in the check-in inbox`);
    console.log('  deciding the check-in of the planned client');
    const path = `/admin/panel/checkins/${id}`;
    await web.patch(await web.get(path), path, { decision: 'modify', kcal_pct: '5', volume_pct: '-15', comment: REVIEW_COMMENT });
    inbox = await web.get('/admin/panel/checkins');
  }

  const pendingReviewId = inboxReviewId(inbox, 'pending', coached.name);
  const decidedReviewId = inboxReviewId(inbox, 'recent', planned.name);
  if (!pendingReviewId || !decidedReviewId) throw new Error('The demo check-in reviews are not in the inbox');
  return { pendingReviewId, decidedReviewId };
}

// Calendar of the coached client (NUTRI-053). The captures `entrenador-calendario*`
// apply blocks through the web panel (clicks), which creates plans for Javier
// Torres; «Hoy» of that client must stay empty («Tu entrenador prepara tu
// plan»). So each run starts by undoing every operation left by the last one
// (undo also deletes the plans it created that ended up empty). Idempotent.
async function clearCoachedCalendar(token, orgId, linkId) {
  for (let i = 0; i < 30; i += 1) {
    const res = await api('POST', `/organizations/${orgId}/clients/${linkId}/calendar/undo`, { token });
    if (res.status === 422 && res.json?.code === 'nothing_to_undo') return;
    expectOk(res, 'undo calendar operation');
  }
  throw new Error('Could not clear the calendar of the coached client');
}

// Monday of the ISO week of a date (local time, like the capture browser).
function mondayOf(date) {
  const monday = new Date(date);
  monday.setDate(date.getDate() - ((date.getDay() + 6) % 7));
  return monday;
}

function isoDate(date) {
  const p = (n) => String(n).padStart(2, '0');
  return `${date.getFullYear()}-${p(date.getMonth() + 1)}-${p(date.getDate())}`;
}

// Recipe library and nutrition blocks of the demo organization (NUTRI-052),
// through the public API only (§11, §12). Idempotent like the training ones:
// looked up by name, created only when missing.
async function ensureCoachNutrition(token, orgId) {
  const recipesPath = `/organizations/${orgId}/library/recipes`;
  const recipes = expectOk(await api('GET', recipesPath, { token }), 'list library recipes');
  const recipeByName = (name) => {
    const found = recipes.find((r) => r.name === name);
    if (!found) throw new Error(`Recipe «${name}» is not in the library of the demo organization`);
    return found;
  };

  let own = recipes.find((r) => r.name === OWN_RECIPE.name && r.origin === 'organization');
  if (!own) {
    const foods = expectOk(await api('GET', `/organizations/${orgId}/library/foods`, { token }), 'list library foods');
    const rows = OWN_RECIPE.foods.map(({ food, ...row }) => {
      const found = foods.find((f) => f.name === food);
      if (!found) throw new Error(`Food «${food}» is not in the library of the demo organization`);
      return { food_id: found.id, ...row };
    });
    console.log(`  creating the own recipe «${OWN_RECIPE.name}»`);
    own = expectOk(await api('POST', recipesPath, { token, body: { item: { ...OWN_RECIPE, foods: rows } } }), 'create own recipe');
  }
  const globalRecipe = recipeByName(GLOBAL_RECIPE);
  const recipeRows = (rows) =>
    rows.map(({ recipe, own: isOwn, ...row }) => ({ recipe_id: isOwn ? own.id : recipeByName(recipe).id, ...row }));

  const blocksPath = `/organizations/${orgId}/blocks`;
  const existing = expectOk(await api('GET', `${blocksPath}?kind=meal,nutrition_day,nutrition_week`, { token }), 'list blocks');
  async function ensureBlock(kind, name, body) {
    const found = existing.find((b) => b.kind === kind && b.name === name);
    if (found) return found;
    console.log(`  creating the block «${name}»`);
    const block = { kind, name, status: 'published', ...body };
    return expectOk(await api('POST', blocksPath, { token, body: { block } }), `create block ${name}`);
  }

  const { name: mealName, recipes: mealRows, ...mealRest } = MEAL_BLOCK;
  const meal = await ensureBlock('meal', mealName, { ...mealRest, recipes: recipeRows(mealRows) });
  const days = {};
  for (const { name, recipes: rows, ...rest } of DAY_BLOCKS) {
    days[name] = await ensureBlock('nutrition_day', name, { ...rest, recipes: recipeRows(rows) });
  }
  const { name: weekName, slots, ...weekRest } = NUTRITION_WEEK_BLOCK;
  const weekSlots = slots.flatMap(([day, offsets]) => offsets.map((d) => ({ child_block_id: days[day].id, day_offset: d })));
  const week = await ensureBlock('nutrition_week', weekName, { ...weekRest, slots: weekSlots });

  return {
    ownRecipeId: own.id,
    globalRecipeId: globalRecipe.id,
    mealBlockId: meal.id,
    dayBlockId: days['Día de entreno'].id,
    nutritionWeekBlockId: week.id,
  };
}

// Client with a coach plan (NUTRI-054), through the public API only: Nuria Gil
// joins Marta Vidal, gets last and this week of «Semana base», today's
// «Fuerza A» (locked, with a note) plus a second session, this week of the
// diet block (today's lunch locked, with a note) and reports on the three
// sessions before today (two done with RPE and comment, one skipped). Each
// run only fills what is missing; the feedback PUTs are idempotent.
async function ensurePlannedClient(ownerToken, orgId, blocks) {
  const { planned } = ACCOUNTS;
  let client = await ensureLogin(planned);
  if (!client?.user.coach) {
    const invitation = expectOk(await api('POST', `/organizations/${orgId}/clients`, { token: ownerToken, body: {} }), 'invite the planned client');
    if (!client) client = await ensureLogin(planned, { invitation_code: invitation.code });
    else expectOk(await api('POST', `/client-invitations/${invitation.code}/accept`, { token: client.token }), 'accept client invitation');
  }
  await ensureProfile(client.token);
  const active = expectOk(await api('GET', `/organizations/${orgId}/clients?status=active`, { token: ownerToken }), 'list clients');
  const link = active.find((l) => l.client?.email === planned.email);
  if (!link) throw new Error(`${planned.email} is not an active client of ${ACCOUNTS.coach.email}`);

  const calendar = `/organizations/${orgId}/clients/${link.id}/calendar`;
  const today = isoToday();
  const monday = isoDate(mondayOf(new Date()));
  const range = async () =>
    expectOk(await api('GET', `${calendar}?from=${shiftDate(monday, -7)}&to=${shiftDate(monday, 6)}`, { token: ownerToken }), 'read calendar').days;
  const apply = async (blockId, startsOn, mode = 'replace') =>
    expectOk(await api('POST', `${calendar}/apply`, { token: ownerToken, body: { block_id: blockId, starts_on: startsOn, mode } }), 'apply block');

  let days = await range();
  for (const start of [shiftDate(monday, -7), monday]) {
    const week = days.filter((d) => d.date >= start && d.date <= shiftDate(start, 6));
    if (!week.some((d) => d.sessions.length)) await apply(blocks.weekBlockId, start);
  }
  if (!days.some((d) => d.date >= monday && d.meals.length)) await apply(blocks.nutritionWeekBlockId, monday);

  days = await range();
  const sessionsToday = () => days.find((d) => d.date === today).sessions;
  if (!sessionsToday().some((s) => s.name === 'Fuerza A')) {
    await apply(blocks.sessionBlockId, today, 'append');
    days = await range();
  }
  if (sessionsToday().length < 2) {
    await apply(blocks.runBlockId, today, 'append');
    days = await range();
  }
  const session = sessionsToday().find((s) => s.name === 'Fuerza A');
  const note = 'Hoy prioriza la técnica. Si algo molesta, para y cuéntamelo.';
  expectOk(await api('PATCH', `${calendar}/sessions/${session.id}`, { token: ownerToken, body: { notes: note, allow_substitutions: false } }), 'edit session');
  const meals = days.find((d) => d.date === today).meals;
  const lunch = meals.find((m) => m.type === 'lunch') ?? meals[0];
  expectOk(
    await api('PATCH', `${calendar}/meals/${lunch.id}`, { token: ownerToken, body: { notes: 'Tómala un par de horas antes de entrenar.', allow_substitutions: false } }),
    'edit meal',
  );

  const past = days.filter((d) => d.date < today).flatMap((d) => d.sessions).slice(-3).reverse();
  const reports = [
    { status: 'done', rpe: 7, comment: 'Buenas sensaciones. La última serie me ha costado.' },
    { status: 'skipped', comment: 'Salí tarde del trabajo y no llegué.' },
    { status: 'done', rpe: 5, comment: 'Suave y sin molestias.' },
  ];
  for (const [i, body] of reports.entries()) {
    expectOk(await api('PUT', `/sessions/${past[i].id}/feedback`, { token: client.token, body }), 'session feedback');
  }

  const training = expectOk(await api('GET', '/training-plans', { token: client.token }), 'list training plans');
  const nutrition = expectOk(await api('GET', '/nutrition-plans', { token: client.token }), 'list nutrition plans');
  await ensureConversation(ownerToken, client.token, orgId, link.id, session.id);
  return {
    planLinkId: link.id,
    planSessionId: session.id,
    planDoneSessionId: past[0].id,
    planSkippedSessionId: past[1].id,
    planTrainingPlanId: session.training_plan_id ?? training[0].id,
    planDoneTrainingPlanId: past[0].training_plan_id,
    planSkippedTrainingPlanId: past[1].training_plan_id,
    planNutritionPlanId: nutrition[0].id,
  };
}

// NUTRI-060: a conversation between the coach and the planned client. The
// coach comments on today's session (anchored); the client answers. Reruns
// keep one message unread on each side (the captures mark threads as read),
// so the inbox, the file button and the app badge always have a number.
const CONVERSATION = [
  { from: 'coach', body: 'He visto que la sesión de hoy te cuadra bien. Empieza ligera y sube el peso solo si la técnica sale limpia.', anchor: true },
  { from: 'client', body: 'Perfecto, gracias. Hoy llego con buenas piernas.' },
];
const MAX_DEMO_MESSAGES = 8;
const FOLLOW_UPS = {
  coach: 'Cuando termines, cuéntame qué tal ha ido.',
  client: 'Una duda: ¿puedo cambiar la carrera de mañana a la tarde?',
};

async function ensureConversation(ownerToken, clientToken, orgId, linkId, sessionId) {
  const coachPath = `/organizations/${orgId}/clients/${linkId}/conversation`;
  const send = async (from, body, anchorSessionId) =>
    expectOk(
      await api('POST', `${from === 'coach' ? coachPath : '/conversation'}/messages`, {
        token: from === 'coach' ? ownerToken : clientToken,
        body: { body, ...(anchorSessionId ? { session_id: anchorSessionId } : {}) },
      }),
      'send message',
    );
  let coachSide = expectOk(await api('GET', coachPath, { token: ownerToken }), 'read conversation');
  if (!coachSide.last_message_at) {
    console.log('  starting the coach-client conversation');
    for (const m of CONVERSATION) await send(m.from, m.body, m.anchor ? sessionId : null);
  }
  coachSide = expectOk(await api('GET', coachPath, { token: ownerToken }), 'read conversation');
  // Follow-ups are capped so the demo thread does not grow on every run.
  const thread = expectOk(await api('GET', '/conversation/messages?limit=100', { token: clientToken }), 'read messages');
  if (thread.messages.length >= MAX_DEMO_MESSAGES) return;
  if (coachSide.unread_count === 0) await send('client', FOLLOW_UPS.client);
  if (thread.unread_count === 0) await send('coach', FOLLOW_UPS.coach);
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
  // An engine run shows the session guide (NUTRI-107); prefer one still pending.
  const runs = sessions.filter((s) => s.guide);
  const runSession = runs.find((s) => !s.completed) ?? runs[0];
  if (!runSession) throw new Error('The demo training plan has no run session with a guide');

  console.log(`Seeding coach organization of ${ACCOUNTS.coach.email}`);
  const { organizationId, coachUserId, assistantUserId, ownerToken, memberInvitationToken, accountInvitationToken } =
    await ensureCoachOrganization();

  console.log(`Seeding the clients of ${ACCOUNTS.coach.email}`);
  const previousState = JSON.parse(await readFile(STATE_FILE, 'utf8').catch(() => '{}'));
  const { clientInvitationCode, coachedClientLinkId, coachedClientUserId, invitedClientLinkId, injuryCreatedOn } = await ensureCoachClients(
    ownerToken,
    organizationId,
    assistantUserId,
    previousState,
  );

  console.log(`Seeding the library and blocks of ${ACCOUNTS.coach.email}`);
  const { runBlockId, sessionBlockId, weekBlockId, programBlockId } = await ensureCoachBlocks(ownerToken, organizationId);
  const nutritionIds = await ensureCoachNutrition(ownerToken, organizationId);

  console.log(`Seeding the client with a coach plan ${ACCOUNTS.planned.email}`);
  const plannedIds = await ensurePlannedClient(ownerToken, organizationId, {
    weekBlockId,
    sessionBlockId,
    runBlockId,
    nutritionWeekBlockId: nutritionIds.nutritionWeekBlockId,
  });

  console.log('Seeding the check-in reviews (NUTRI-061)');
  const reviewIds = await ensureCheckinReviews();

  console.log('Clearing the demo calendar of the coached client (NUTRI-053)');
  await clearCoachedCalendar(ownerToken, organizationId, coachedClientLinkId);

  const state = {
    athleteUserId: me.id,
    trainingPlanId: training.id,
    sessionId: session.id,
    runSessionId: runSession.id,
    nutritionPlanId: nutrition.id,
    organizationId,
    coachUserId,
    memberInvitationToken,
    accountInvitationToken,
    clientInvitationCode,
    coachedClientLinkId,
    coachedClientUserId,
    invitedClientLinkId,
    injuryCreatedOn,
    sessionBlockId,
    weekBlockId,
    programBlockId,
    thisMonday: isoDate(mondayOf(new Date())),
    ...nutritionIds,
    ...plannedIds,
    ...reviewIds,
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
