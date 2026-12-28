// Critical cross-stack flow, as one serial spec (each step builds on the data
// of the previous one):
//   coach registers -> signs in to /admin -> invites a client -> the client
//   joins in the Expo web app -> the coach builds blocks and applies them to
//   the client's calendar -> the client sees them and marks one done -> both
//   get the PDF of the week -> the client sends the weekly check-in -> the
//   coach reviews it in the panel.
// Own data only: every account is e2e.<run id>.*@e2e.nutriforma.test.
import { readFileSync } from 'node:fs';
import { expect, test } from '@playwright/test';
import { api, expectOk, login, register } from '../lib/api.mjs';
import { API_BASE, CLIENT_BASE, PASSWORD, RUN_ID, emailFor, todayIso } from '../lib/env.mjs';
import { signInClient, signInPanel } from '../lib/sign-in.mjs';

const coach = { email: emailFor('coach'), name: `Entrenador E2E ${RUN_ID}`, organization: `Estudio E2E ${RUN_ID}` };
const client = { email: emailFor('client'), name: `Cliente E2E ${RUN_ID}` };
const SESSION_BLOCK = `Fuerza E2E ${RUN_ID}`;
const DAY_BLOCK = `Dia E2E ${RUN_ID}`;

// State shared by the steps of the flow.
const flow = { clientLinkId: null, invitationCode: null, coachToken: null, clientToken: null, recipeName: null };

test.describe.configure({ mode: 'serial' });

test.describe('coach and client flow', () => {
  let coachContext;
  let clientContext;
  let panel;
  let app;

  test.beforeAll(async ({ browser }) => {
    // Two isolated browsers: the coach on /admin, the athlete on the app.
    coachContext = await browser.newContext();
    clientContext = await browser.newContext();
    panel = await coachContext.newPage();
    app = await clientContext.newPage();
  });

  test.afterAll(async () => {
    await coachContext?.close();
    await clientContext?.close();
  });

  test('the coach registers and signs in to the panel', async () => {
    const session = await register({
      email: coach.email,
      password: PASSWORD,
      name: coach.name,
      role: 'coach',
      organization_name: coach.organization,
    });
    flow.coachToken = session.token;
    expect(session.user.memberships.some((m) => m.role === 'owner')).toBe(true);

    await signInPanel(panel, { email: coach.email, password: PASSWORD });
    await expect(panel).toHaveURL(/\/admin\/panel/);
    await expect(panel.getByText(coach.organization).filter({ visible: true }).first()).toBeVisible();
  });

  test('the coach invites a client and gets the code', async () => {
    await panel.goto(`${API_BASE}/admin/panel/clients/new`);
    await panel.getByLabel('Email del cliente (opcional)').fill(client.email);
    await panel.getByRole('button', { name: 'Crear invitación' }).click();

    await expect(panel.getByText('Invitación creada.', { exact: false })).toBeVisible();
    await expect(panel.getByText(`Solo podrá aceptarla ${client.email}.`)).toBeVisible();
    flow.invitationCode = (await panel.locator('code').first().innerText()).trim();
    expect(flow.invitationCode).toMatch(/^[A-Z0-9-]{6,}$/);
    flow.clientLinkId = new URL(panel.url()).pathname.split('/').pop();
  });

  test('the client joins with the invitation in the app', async () => {
    await app.goto(`${CLIENT_BASE}/join/${flow.invitationCode}`);
    await expect(app.getByText('Te han invitado')).toBeVisible();
    await app.getByText('Crear cuenta y unirme', { exact: true }).click();

    await expect(app.getByText(`Código de invitación: ${flow.invitationCode}`)).toBeVisible();
    await app.getByPlaceholder('Tu nombre').fill(client.name);
    await app.getByPlaceholder('tu@email.com').fill(client.email);
    await app.locator('input[type="password"]').fill(PASSWORD);
    await app.getByRole('checkbox', { name: /Acepto el tratamiento de mis datos/ }).click();
    await app.getByText('Crear cuenta', { exact: true }).last().click();
    // A brand-new account lands on the profile wizard.
    await expect(app).toHaveURL(/\/onboarding/);

    // The initial profile is filled through the API (the wizard is covered by
    // the mobile tests): same account, so the app picks it up on reload.
    const session = await login(client.email, PASSWORD);
    flow.clientToken = session.token;
    expect(session.user.coach).toBeTruthy();
    expectOk(
      await api('POST', '/profiles', {
        token: flow.clientToken,
        body: {
          profile: {
            age: 34, sex: 'female', weight: 64, height: 168, body_fat_pct: 24, goal: 'performance',
            sport: 'trail', level: 'intermediate', days_per_week: 4, session_minutes: 60,
            equipment: 'gym', diet_prefs: [], allergies: [],
          },
        },
      }),
      'create profile',
    );

    // The invitation is now an active client of the coach.
    await panel.goto(`${API_BASE}/admin/panel/clients`);
    await expect(panel.getByText(client.name).first()).toBeVisible();
  });

  test('the coach creates a training block and a diet block in the library', async () => {
    // Training session block through the editor UI.
    await panel.goto(`${API_BASE}/admin/panel/blocks?kind=training_session`);
    await panel.getByRole('link', { name: 'Nueva sesión' }).first().click();
    await panel.getByLabel('Nombre', { exact: true }).fill(SESSION_BLOCK);
    await panel.locator('select[name="block[sport]"]').selectOption('trail');
    // The picker opens by itself on an empty session; changing the sport
    // reloads its results, so wait for them before adding the first one.
    await expect(panel.locator('#block-picker-search')).toBeVisible();
    await panel.waitForLoadState('networkidle');
    const firstResult = panel.locator('#block_picker_results [data-picker-result]').first();
    await expect(firstResult).toBeVisible();
    await firstResult.locator('[data-action="block-editor#add"]').click();
    await expect(panel.locator('[data-block-editor-target="row"]')).toHaveCount(1);
    const status = panel.locator('#block-status');
    if (await status.count()) await status.selectOption('published');
    await panel.getByRole('button', { name: 'Guardar' }).click();
    await expect(panel.locator('#block-errors')).toHaveCount(0);
    await expect(panel).not.toHaveURL(/\/blocks\/new/);
    await panel.goto(`${API_BASE}/admin/panel/blocks?kind=training_session`);
    await expect(panel.getByText(SESSION_BLOCK).first()).toBeVisible();

    // Diet day block (its editor is a heavy recipe composer): through the API,
    // then checked in the library list of the panel.
    const org = (await login(coach.email, PASSWORD)).user.memberships.find((m) => m.role === 'owner').organization_id;
    const recipes = expectOk(await api('GET', `/organizations/${org}/library/recipes`, { token: flow.coachToken }), 'list recipes');
    const global = recipes.find((r) => r.origin === 'global') ?? recipes[0];
    expect(global, 'the catalog has at least one recipe').toBeTruthy();
    flow.recipeName = global.name;
    expectOk(
      await api('POST', `/organizations/${org}/blocks`, {
        token: flow.coachToken,
        body: {
          block: {
            kind: 'nutrition_day', name: DAY_BLOCK, status: 'published',
            recipes: [{ recipe_id: global.id, servings: 1, meal_type: 'lunch', time: '14:00' }],
          },
        },
      }),
      'create the diet day block',
    );
    await panel.goto(`${API_BASE}/admin/panel/blocks?kind=nutrition_day`);
    await expect(panel.getByText(DAY_BLOCK).first()).toBeVisible();
  });

  test('the coach applies both blocks to the client calendar', async () => {
    const today = todayIso();
    for (const name of [SESSION_BLOCK, DAY_BLOCK]) {
      await panel.goto(`${API_BASE}/admin/panel/clients/${flow.clientLinkId}/calendar`);
      // «Aplicar bloque» opens the dialog: pick the block and the start date.
      await panel.getByRole('link', { name: 'Aplicar bloque' }).filter({ visible: true }).first().click();
      await panel.locator('#calendar-apply-block').selectOption({ label: name });
      await panel.locator('#calendar-apply-starts-on').fill(today);
      await panel.getByRole('button', { name: 'Ver vista previa' }).click();
      await panel.getByRole('button', { name: 'Confirmar', exact: true }).click();
      // The notice names the block, so it cannot be the one of the previous apply.
      await expect(panel.getByText(`«${name}» aplicado`, { exact: false }).filter({ visible: true }).first()).toBeVisible();
    }
    await expect(panel.locator(`#calendar-day-${today} .calendar-item-session`)).toHaveCount(1);
    await expect(panel.locator(`#calendar-day-${today} .calendar-item-meal`)).toHaveCount(1);
  });

  test('the client sees the planned session and meals and marks the session done', async () => {
    await signInClient(app, { email: client.email, password: PASSWORD });
    await app.goto(`${CLIENT_BASE}/plan`);
    await expect(app.getByText('Entreno de hoy').first()).toBeVisible();
    await expect(app.getByText('Comidas de hoy').first()).toBeVisible();
    await expect(app.getByText(flow.recipeName).first()).toBeVisible();
    await expect(app.getByText(SESSION_BLOCK).first()).toBeVisible();
    await app.getByText(/Empezar entreno|Ver entreno/).first().click();
    // The detail walks the exercises one by one (the block has a single one).
    // Finishing the last one completes the session from the API answer; the
    // manual «Marcar entreno como hecho» only flashes by while it is in flight.
    await app.getByText(/^Terminar:/).first().click();
    await expect(app.getByText('Entreno completado').first()).toBeVisible();

    // The coach's calendar shows the check of the completed session.
    await panel.goto(`${API_BASE}/admin/panel/clients/${flow.clientLinkId}/calendar`);
    await expect(panel.locator(`#calendar-day-${todayIso()} .calendar-item-session.calendar-item-done`)).toBeVisible();
  });

  test('the coach exports the week as a PDF and the client opens theirs from the app', async () => {
    // This week is rendered in the request: no Sidekiq needed.
    await panel.goto(`${API_BASE}/admin/panel/clients/${flow.clientLinkId}/calendar`);
    await panel.getByRole('link', { name: 'Exportar PDF' }).click();
    await panel.locator('#plan-export-form button[type="submit"]').click();
    const [download] = await Promise.all([panel.waitForEvent('download'), panel.locator('#plan-export-download').click()]);
    expect(download.suggestedFilename()).toMatch(/^plan-.+\.pdf$/);
    expect(readFileSync(await download.path()).subarray(0, 4).toString()).toBe('%PDF');

    // The app asks the API for it and shows it in the tab opened by the tap.
    await app.goto(`${CLIENT_BASE}/plan`);
    const [tab, response] = await Promise.all([
      app.waitForEvent('popup'),
      app.waitForResponse((res) => res.url().includes('/v1/plans/pdf') && res.request().method() === 'GET'),
      app.getByRole('button', { name: 'Abrir PDF de la semana' }).click(),
    ]);
    expect(response.status()).toBe(200);
    expect(response.headers()['content-type']).toContain('application/pdf');
    await expect(app.getByText('No pudimos preparar el PDF. Inténtalo de nuevo.')).toHaveCount(0);
    await tab.close();
  });

  test('the client sends the weekly check-in', async () => {
    await app.goto(`${CLIENT_BASE}/checkin`);
    await expect(app.getByText('Pregunta 1 de 6')).toBeVisible();
    const next = app.getByText('Siguiente', { exact: true });
    await app.getByLabel('Peso, kg', { exact: true }).fill('64.5');
    await next.click();
    await app.getByText('Del todo', { exact: true }).click();
    await next.click();
    await app.getByText('1', { exact: true }).first().click();
    await next.click();
    await app.getByText('Normal', { exact: true }).click();
    await next.click();
    await app.getByText('Normal', { exact: true }).click();
    await next.click();
    await app.getByText('Bien', { exact: true }).click();
    await next.click();
    await app.getByText('Saltar este paso', { exact: true }).click();

    await expect(app.getByText(/Semana \d+ · completado/)).toBeVisible();
    await expect(app.getByText('Tu entrenador lo revisará')).toBeVisible();
  });

  test('the coach sees the check-in and reviews it', async () => {
    await panel.goto(`${API_BASE}/admin/panel/checkins`);
    await expect(panel.getByText(client.name).first()).toBeVisible();
    await expect(panel.getByText('Pendiente de revisión').first()).toBeVisible();
    await panel.getByText(client.name).first().click();
    await expect(panel.getByText('Respuestas del check-in')).toBeVisible();

    const comment = `Buen trabajo ${RUN_ID}`;
    await panel.getByLabel('Aplicar', { exact: false }).first().check();
    await panel.getByLabel('Comentario para tu cliente (opcional)').fill(comment);
    await panel.getByRole('button', { name: 'Confirmar decisión' }).click();
    await expect(panel.getByText('Decisión', { exact: true }).first()).toBeVisible();
    await expect(panel.getByText(comment)).toBeVisible();

    // The inbox moves it to «Revisados recientemente».
    await panel.goto(`${API_BASE}/admin/panel/checkins`);
    await expect(panel.getByText('Todo revisado: no hay check-ins pendientes.')).toBeVisible();

    // And the athlete sees the decision and the comment in the app.
    await app.goto(`${CLIENT_BASE}/checkin`);
    await expect(app.getByText(comment)).toBeVisible();
  });
});
