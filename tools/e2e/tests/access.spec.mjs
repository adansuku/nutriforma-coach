// Small independent checks of the doors of the platform: nothing here depends
// on the main flow, and each test creates its own throwaway account.
import { expect, test } from '@playwright/test';
import { api, register } from '../lib/api.mjs';
import { API_BASE, PASSWORD, emailFor } from '../lib/env.mjs';

test('the coach panel asks anonymous visitors to sign in', async ({ page }) => {
  await page.goto(`${API_BASE}/admin/panel`);
  await expect(page).toHaveURL(/\/admin\/sign_in/);
});

test('a wrong password keeps the visitor on the sign-in form', async ({ page }) => {
  const email = emailFor('access-coach');
  await register({ email, password: PASSWORD, name: 'Acceso E2E', role: 'coach', organization_name: 'Acceso E2E' });
  await page.goto(`${API_BASE}/admin/sign_in`);
  await page.locator('input[name="admin[email]"]').fill(email);
  await page.locator('input[name="admin[password]"]').fill('not-the-password');
  await page.locator('form [type="submit"]').click();
  // The error only shows once the server has answered.
  await expect(page.getByText('contraseña no válidos', { exact: false })).toBeVisible();
  await page.goto(`${API_BASE}/admin/panel`);
  await expect(page).toHaveURL(/\/admin\/sign_in/);
});

test('an athlete without organization cannot open the coach panel', async ({ page }) => {
  const email = emailFor('access-athlete');
  await register({ email, password: PASSWORD, name: 'Deportista E2E' });
  await page.goto(`${API_BASE}/admin/sign_in`);
  await page.locator('input[name="admin[email]"]').fill(email);
  await page.locator('input[name="admin[password]"]').fill(PASSWORD);
  await page.locator('form [type="submit"]').click();
  // Right password, but the form answers that the account belongs to the app.
  await expect(page.getByText('Tu cuenta es de deportista', { exact: false })).toBeVisible();
  await page.goto(`${API_BASE}/admin/panel`);
  await expect(page).toHaveURL(/\/admin\/sign_in/);
});

test('the API rejects requests without a token', async () => {
  const res = await api('GET', '/profiles/me');
  expect(res.status).toBe(401);
});
