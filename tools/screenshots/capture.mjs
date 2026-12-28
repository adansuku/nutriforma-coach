// Captures every screen in screens.json with Playwright (Chromium headless)
// into docs/manual/img/<screen>-<viewport>.png.
// Usage: node capture.mjs [--only name1,name2]
// Expects the Expo web build served at SCREENSHOTS_CLIENT_BASE and the
// backend at SCREENSHOTS_API_BASE (run.sh takes care of both).
import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { chromium } from 'playwright';
import { ACCOUNTS, API_BASE } from './accounts.mjs';
import { renderPdfPage } from './lib/pdf-page.mjs';
import { PRIVATE_EMAIL_RE } from './lib/privacy.mjs';
import { VIEWPORTS, fillPath, fillText, imageName, gatePath, isApiCall, parseScreens, selectScreens, viewportFor } from './lib/screens.mjs';

const CLIENT_BASE = process.env.SCREENSHOTS_CLIENT_BASE ?? 'http://localhost:8090';
const IMG_DIR = fileURLToPath(new URL('../../docs/manual/img/', import.meta.url));
const SCREENS_FILE = fileURLToPath(new URL('./screens.json', import.meta.url));
const STATE_FILE = fileURLToPath(new URL('./.state.json', import.meta.url));
const TIMEOUT = 20_000;
// Neutral box over masked text (real people's emails), close to the UI greys.
const MASK_COLOR = '#E5E7EB';
// A `loading` screen is captured after this wait: its requests never answer.
const LOADING_WAIT = 1500;

function parseArgs(argv) {
  const i = argv.indexOf('--only');
  return { only: i >= 0 && argv[i + 1] ? argv[i + 1].split(',').map((s) => s.trim()).filter(Boolean) : [] };
}

async function signInClient(page, account) {
  await page.goto(`${CLIENT_BASE}/login`, { waitUntil: 'networkidle' });
  await page.locator('input[type="email"]').fill(account.email);
  await page.locator('input[type="password"]').fill(account.password);
  await page.getByText('Entrar', { exact: true }).click();
  await page.waitForURL((url) => !url.pathname.startsWith('/login'), { timeout: TIMEOUT });
}

async function signInStaff(page, account) {
  await page.goto(`${API_BASE}/admin/sign_in`, { waitUntil: 'networkidle' });
  await page.locator('input[name="admin[email]"]').fill(account.email);
  await page.locator('input[name="admin[password]"]').fill(account.password);
  await Promise.all([page.waitForURL((url) => !url.pathname.endsWith('/sign_in'), { timeout: TIMEOUT }), page.locator('form [type="submit"]').click()]);
}

// One browser context per (app, account, viewport), signed in once.
async function contextFor(browser, cache, screen, viewport) {
  const key = `${screen.app}:${screen.account}:${viewport}`;
  if (cache.has(key)) return cache.get(key);
  const { width, height, ...device } = VIEWPORTS[viewport];
  const context = await browser.newContext({
    viewport: { width, height },
    ...device,
    locale: 'es-ES',
    timezoneId: 'Europe/Madrid',
    reducedMotion: 'reduce',
    colorScheme: 'light',
  });
  const page = await context.newPage();
  if (screen.account !== 'anonymous') {
    // Staff and coaches share the /admin sign-in form (NUTRI-073).
    if (screen.app === 'staff') await signInStaff(page, ACCOUNTS[screen.account]);
    else await signInClient(page, ACCOUNTS[screen.account]);
  }
  const entry = { context, page };
  cache.set(key, entry);
  return entry;
}

// Fakes the API answer of a screen state (`api` in screens.json). The first
// call to each session-gate path gets the real answer, so the app lets the
// screen in and the screen itself is what shows the state.
async function fakeApi(page, state) {
  const passed = new Set();
  await page.route(
    (url) => isApiCall(url.href, API_BASE),
    (route) => {
      const gate = gatePath(route.request().url());
      if (gate && !passed.has(gate)) {
        passed.add(gate);
        return route.continue();
      }
      if (state === 'offline') return route.abort('internetdisconnected');
      if (state === 'error') return route.fulfill({ status: 500, contentType: 'application/json', body: JSON.stringify({ error: 'Internal Server Error' }) });
      return undefined; // loading: never answered
    },
  );
}

async function settle(page, screen, state) {
  if (screen.api === 'loading') await page.waitForTimeout(LOADING_WAIT);
  else await page.waitForLoadState('networkidle', { timeout: TIMEOUT }).catch(() => {});
  // Screens behind a few taps (a later step of a form): click each visible
  // text in order, exact match, and let the UI react before the next one.
  // A { label } click targets an icon-only control by its accessible name.
  // A { fill, value } step types into the input with that accessible name.
  // Only visible matches count: /admin renders the nav twice (side rail and
  // the hidden mobile menu), so the first match may be the hidden one.
  for (const raw of screen.clicks) {
    const click = typeof raw === 'string' ? fillText(raw, state) : { ...raw, ...(raw.label ? { label: fillText(raw.label, state) } : {}) };
    const target = typeof click === 'string' ? page.getByText(click, { exact: true }) : page.getByLabel(click.fill ?? click.label, { exact: true });
    const control = target.filter({ visible: true }).first();
    if (click.fill) await control.fill(click.value, { timeout: TIMEOUT });
    else await control.click({ timeout: TIMEOUT });
    await page.waitForTimeout(300);
  }
  if (screen.waitFor) {
    await page.getByText(screen.waitFor, { exact: false }).filter({ visible: true }).first().waitFor({ state: 'visible', timeout: TIMEOUT });
  }
  // Long screens that scroll inside their own container: bring this text into view.
  if (screen.scrollTo) {
    await page.getByText(screen.scrollTo, { exact: false }).filter({ visible: true }).first().scrollIntoViewIfNeeded({ timeout: TIMEOUT });
  }
  await page.evaluate(() => document.fonts.ready);
  // Let layout and images finish after the last request.
  await page.waitForTimeout(600);
}

async function main() {
  const { only } = parseArgs(process.argv.slice(2));
  const screens = selectScreens(parseScreens(JSON.parse(await readFile(SCREENS_FILE, 'utf8'))), only);
  const state = JSON.parse(await readFile(STATE_FILE, 'utf8').catch(() => '{}'));
  await mkdir(IMG_DIR, { recursive: true });

  const browser = await chromium.launch();
  const cache = new Map();
  const failures = [];
  try {
    for (const screen of screens) {
      const base = screen.app === 'staff' ? API_BASE : CLIENT_BASE;
      for (const viewport of screen.viewports) {
        const file = imageName(screen.name, viewport);
        let faked = null;
        try {
          const { page, context } = await contextFor(browser, cache, screen, viewport);
          // Contexts are shared between screens: set the size every time.
          await page.setViewportSize(viewportFor(screen, viewport));
          if (screen.api) {
            faked = page;
            await fakeApi(page, screen.api);
          }
          await page.goto(`${base}${fillPath(screen.path, state)}`, { waitUntil: 'domcontentloaded', timeout: TIMEOUT });
          await settle(page, screen, state);
          if (screen.pdf) {
            // The captured file is the PDF behind a link, page `pdf.page` drawn by pdf.js.
            const href = await page.locator(screen.pdf.link).first().getAttribute('href', { timeout: TIMEOUT });
            const response = await context.request.get(new URL(href, page.url()).href);
            if (!response.ok() || !(response.headers()['content-type'] ?? '').includes('pdf')) {
              throw new Error(`${href} did not answer with a PDF (${response.status()})`);
            }
            await writeFile(`${IMG_DIR}${file}`, await renderPdfPage(browser, await response.body(), { pageNumber: screen.pdf.page }));
            console.log(`  ✓ ${file}`);
            continue;
          }
          // The dev DB may hold real accounts: never commit their emails.
          await page.screenshot({
            path: `${IMG_DIR}${file}`,
            fullPage: screen.fullPage,
            animations: 'disabled',
            mask: [page.getByText(PRIVATE_EMAIL_RE)],
            maskColor: MASK_COLOR,
          });
          console.log(`  ✓ ${file}`);
        } catch (err) {
          failures.push(`${file}: ${err.message.split('\n')[0]}`);
          console.error(`  ✗ ${file}: ${err.message.split('\n')[0]}`);
        } finally {
          // Contexts are shared: the next screen of this account gets the real API.
          if (faked) await faked.unrouteAll({ behavior: 'ignoreErrors' });
        }
      }
    }
  } finally {
    await Promise.all([...cache.values()].map(({ context }) => context.close()));
    await browser.close();
  }
  if (failures.length) {
    console.error(`\n${failures.length} capture(s) failed:\n- ${failures.join('\n- ')}`);
    process.exit(1);
  }
  console.log(`\n${screens.reduce((n, s) => n + s.viewports.length, 0)} image(s) written to docs/manual/img/`);
}

main().catch((err) => {
  console.error(err.message);
  process.exit(1);
});
