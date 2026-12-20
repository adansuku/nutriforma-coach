// Demo accounts owned by the screenshot tool (development only).
// The overview screens of the coach panel use the official demo organization
// (demoOwner, NUTRI-065). The manual.* accounts stay for the screens that need
// an exact state (an empty calendar, an open editor...) built by seed.mjs.
export const API_BASE = process.env.SCREENSHOTS_API_BASE ?? 'http://localhost:5002';

export const ACCOUNTS = {
  athlete: {
    email: 'manual.cliente@nutriforma.dev',
    password: 'manualpass123',
    name: 'Laura Martín',
  },
  newcomer: {
    email: 'manual.nuevo@nutriforma.dev',
    password: 'manualpass123',
    name: 'Pablo Ruiz',
  },
  // Coach platform (NUTRI-043): a coach who owns an organization, an
  // assistant who joined it through an invitation, and an email with a
  // pending invitation (never registered), for the staff organization pages.
  // The coach and the assistant also sign in to the web /admin for the coach
  // panel captures (/admin/panel, NUTRI-073).
  coach: {
    email: 'manual.entrenador@nutriforma.dev',
    password: 'manualpass123',
    name: 'Marta Vidal',
    organizationName: 'Estudio Vidal',
    // Name before NUTRI-115 (the demo was a trail studio): seed.mjs renames it.
    previousOrganizationName: 'Estudio Vidal Trail',
  },
  assistant: {
    email: 'manual.asistente@nutriforma.dev',
    password: 'manualpass123',
    name: 'Diego Santos',
  },
  // Second coach of the organization (NUTRI-101), so the owner sees the coach
  // select in the client file and in «Invitar cliente». Joins by invitation.
  coachMember: {
    email: 'manual.coach@nutriforma.dev',
    password: 'manualpass123',
    name: 'Sergio Navarro',
  },
  invitee: {
    email: 'manual.invitado@nutriforma.dev',
  },
  // Coach <-> client link (NUTRI-044): a client who joined the coach above
  // with a client invitation code, for the «Tu entrenador» card and the
  // coach-managed plan state.
  coached: {
    email: 'manual.vinculado@nutriforma.dev',
    password: 'manualpass123',
    name: 'Javier Torres',
  },
  // Client with an applied coach plan and session feedback (NUTRI-054). Apart
  // from `coached`, whose calendar must stay empty.
  planned: {
    email: 'manual.plan@nutriforma.dev',
    password: 'manualpass123',
    name: 'Nuria Gil',
  },
  // Owner of the demo organization built by `bin/rails demo:seed`
  // (NUTRI-065, backend/app/services/demo/accounts.rb); run.sh runs it.
  demoOwner: {
    email: 'owner@demo.nutriforma.dev',
    password: 'demopass123',
    name: 'Elena Marín',
  },
  // Coach of the demo organization (Pablo Ibáñez), with the demo clients such
  // as Carla Núñez (padel). Used for the PDF export captures (NUTRI-039).
  demoCoach: {
    email: 'coach@demo.nutriforma.dev',
    password: 'demopass123',
    name: 'Pablo Ibáñez',
  },
  // Standalone demo athlete of `demo:seed` (NUTRI-030, sport road, no coach):
  // the engine runs for her, so the run session guide (NUTRI-107) is captured
  // with this account (NUTRI-115: Laura Martín is a gym client now).
  runner: {
    email: 'athlete@demo.nutriforma.dev',
    password: 'demopass123',
    name: 'Álex Moreno',
  },
  // The coach Marta Vidal signing in to the athlete app: she only gets the
  // notice that her panel is the web /admin (/coach-web, NUTRI-074).
  coachNotice: {
    email: 'manual.entrenador@nutriforma.dev',
    password: 'manualpass123',
    name: 'Marta Vidal',
  },
  // Coached clients of the demo organization (NUTRI-115), one per sport, for
  // the multisport review of the app (NUTRI-110): each one sees the metrics
  // of their own sport, never running defaults.
  demoGym: {
    email: 'client.gym@demo.nutriforma.dev',
    password: 'demopass123',
  },
  demoPadel: {
    email: 'client.padel@demo.nutriforma.dev',
    password: 'demopass123',
  },
  demoTrail: {
    email: 'client.trail@demo.nutriforma.dev',
    password: 'demopass123',
  },
  // Seeded by backend/db/seeds.rb in development.
  admin: {
    email: process.env.SCREENSHOTS_ADMIN_EMAIL ?? 'admin@nutriforma.dev',
    password: process.env.SCREENSHOTS_ADMIN_PASSWORD ?? 'adminpass123',
  },
};
