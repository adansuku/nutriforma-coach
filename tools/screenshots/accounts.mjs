// Demo accounts owned by the screenshot tool (development only).
// Provisional until NUTRI-030 / NUTRI-065 provide the official demo data.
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
  // Seeded by backend/db/seeds.rb in development.
  admin: {
    email: process.env.SCREENSHOTS_ADMIN_EMAIL ?? 'admin@nutriforma.dev',
    password: process.env.SCREENSHOTS_ADMIN_PASSWORD ?? 'adminpass123',
  },
};
