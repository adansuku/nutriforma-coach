import { fileURLToPath } from 'node:url';
import { defineConfig, devices } from '@playwright/test';

const CLIENT_BASE = process.env.E2E_CLIENT_BASE ?? 'http://localhost:8091';
const API_BASE = process.env.E2E_API_BASE ?? 'http://localhost:5002';
const dist = fileURLToPath(new URL('../../mobile/dist', import.meta.url));
const serve = fileURLToPath(new URL('../screenshots/serve.mjs', import.meta.url));

export default defineConfig({
  testDir: './tests',
  // One serial flow: each step builds on the data of the previous one.
  fullyParallel: false,
  workers: 1,
  retries: process.env.CI ? 1 : 0,
  timeout: 180_000,
  expect: { timeout: 15_000 },
  reporter: process.env.CI ? [['list'], ['html', { open: 'never' }]] : 'list',
  use: {
    ...devices['Desktop Chrome'],
    baseURL: API_BASE,
    locale: 'es-ES',
    timezoneId: 'Europe/Madrid',
    reducedMotion: 'reduce',
    viewport: { width: 1440, height: 900 },
    actionTimeout: 15_000,
    navigationTimeout: 30_000,
    trace: 'retain-on-failure',
    screenshot: 'only-on-failure',
  },
  // The Expo web export (mobile/dist) is served with the screenshots server,
  // which also resolves the dynamic routes (/training/<id>).
  webServer: process.env.E2E_SKIP_WEBSERVER
    ? undefined
    : {
        command: `node ${serve} ${dist} ${new URL(CLIENT_BASE).port || '80'}`,
        url: CLIENT_BASE,
        reuseExistingServer: true,
        timeout: 30_000,
      },
});
