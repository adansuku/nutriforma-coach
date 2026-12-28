// Sign-in helpers, the same real forms the screenshots tool uses.
import { API_BASE, CLIENT_BASE } from './env.mjs';

// /admin/sign_in is shared by the staff and the organization members.
export async function signInPanel(page, { email, password }) {
  await page.goto(`${API_BASE}/admin/sign_in`, { waitUntil: 'networkidle' });
  await page.locator('input[name="admin[email]"]').fill(email);
  await page.locator('input[name="admin[password]"]').fill(password);
  await Promise.all([
    page.waitForURL((url) => !url.pathname.endsWith('/sign_in')),
    page.locator('form [type="submit"]').click(),
  ]);
}

export async function signInClient(page, { email, password }) {
  await page.goto(`${CLIENT_BASE}/login`, { waitUntil: 'networkidle' });
  await page.locator('input[type="email"]').fill(email);
  await page.locator('input[type="password"]').fill(password);
  await page.getByText('Entrar', { exact: true }).click();
  await page.waitForURL((url) => !url.pathname.startsWith('/login'));
}
