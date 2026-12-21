// Password recovery in the app (NUTRI-033): login -> ask for the link ->
// open the one of the email -> new password -> sign in with it.
import { expect, test } from '@playwright/test';
import { api, register } from '../lib/api.mjs';
import { CLIENT_BASE, PASSWORD, RUN_ID, emailFor } from '../lib/env.mjs';
import { emailedResetLink } from '../lib/reset-link.mjs';

const NEW_PASSWORD = 'e2enewpass12345';

test('an athlete recovers the password with the emailed link', async ({ page, browser }) => {
  // The "+" checks that the email survives the trip from login in the URL.
  const email = emailFor('password+reset');
  const { token: oldSession } = await register({ email, password: PASSWORD, name: `Olvido E2E ${RUN_ID}` });

  // Ask for the link, with the email typed in login already filled in.
  await page.goto(`${CLIENT_BASE}/login`);
  await page.getByLabel('Correo electrónico').fill(email);
  await page.getByRole('button', { name: '¿Olvidaste tu contraseña?' }).click();
  await expect(page).toHaveURL(/\/forgot-password/);
  await expect(page.getByLabel('Correo electrónico').filter({ visible: true })).toHaveValue(email);
  const [request] = await Promise.all([
    page.waitForResponse((res) => res.url().endsWith('/v1/auth/password') && res.request().method() === 'POST'),
    page.getByRole('button', { name: 'Enviar enlace' }).click(),
  ]);
  expect(request.status()).toBe(202);
  expect(request.request().postDataJSON()).toEqual({ user: { email } });
  await expect(page.getByText('Revisa tu correo')).toBeVisible();

  // The email is opened in another browser, with nothing of the first one.
  const link = emailedResetLink(email);
  expect(link.startsWith(`${CLIENT_BASE}/reset-password?token=`)).toBe(true);
  const context = await browser.newContext();
  const mail = await context.newPage();
  await mail.goto(link);
  await mail.getByLabel('Nueva contraseña').fill(NEW_PASSWORD);
  await mail.getByLabel('Repite la contraseña').fill(NEW_PASSWORD);
  await mail.getByRole('button', { name: 'Guardar contraseña' }).click();
  await expect(mail.getByText('Contraseña cambiada')).toBeVisible();

  // The old password and the old session are gone.
  expect((await api('POST', '/auth/login', { body: { user: { email, password: PASSWORD } } })).status).toBe(401);
  expect((await api('GET', '/users/me', { token: oldSession })).status).toBe(401);

  // Sign in with the new one, from the button of the confirmation.
  await mail.getByRole('button', { name: 'Entrar', exact: true }).click();
  await expect(mail).toHaveURL(/\/login$/);
  await mail.getByLabel('Correo electrónico').fill(email);
  await mail.getByLabel('Contraseña', { exact: true }).fill(NEW_PASSWORD);
  await mail.getByRole('button', { name: 'Entrar', exact: true }).click();
  // A brand-new account lands on the profile wizard.
  await expect(mail).toHaveURL(/\/onboarding/);

  // The link works only once.
  await mail.goto(link);
  await mail.getByLabel('Nueva contraseña').fill('another12345');
  await mail.getByLabel('Repite la contraseña').fill('another12345');
  await mail.getByRole('button', { name: 'Guardar contraseña' }).click();
  await expect(mail.getByText('El enlace no es válido o ha caducado.', { exact: false })).toBeVisible();
  await expect(mail.getByRole('button', { name: 'Pedir un enlace nuevo' })).toBeVisible();
  await context.close();
});
