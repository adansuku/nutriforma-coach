import { test } from 'node:test';
import assert from 'node:assert/strict';
import { expectedImages, fillPath, fillText, imageName, gatePath, isApiCall, parseScreens, selectScreens, viewportFor } from '../lib/screens.mjs';

test('parseScreens applies defaults per app', () => {
  const [client, staff] = parseScreens([
    { name: 'hoy', app: 'client', path: '/plan' },
    { name: 'admin-panel', app: 'staff', path: '/admin' },
  ]);
  assert.equal(client.account, 'athlete');
  assert.deepEqual(client.viewports, ['desktop', 'mobile']);
  assert.equal(client.fullPage, false);
  assert.equal(staff.account, 'admin');
});

test('parseScreens reports every problem at once', () => {
  assert.throws(
    () =>
      parseScreens([
        { name: 'Bad Name', app: 'client', path: '/x' },
        { name: 'ok', app: 'coach', path: 'plan' },
        { name: 'ok', app: 'client', path: '/y', viewports: ['tablet'] },
        { name: 'other', app: 'staff', path: '/admin', account: 'athlete' },
      ]),
    (err) => {
      for (const part of ['kebab-case', 'app must be', 'must start with /', 'duplicated', 'viewports', 'account must be']) {
        assert.match(err.message, new RegExp(part));
      }
      return true;
    },
  );
});

test('parseScreens rejects a non-array and empty waitFor', () => {
  assert.throws(() => parseScreens({}), /must be an array/);
  assert.throws(() => parseScreens([{ name: 'a', app: 'client', path: '/', waitFor: '' }]), /waitFor/);
});

test('parseScreens keeps clicks in order and rejects empty ones', () => {
  const [plain, stepped] = parseScreens([
    { name: 'a', app: 'client', path: '/a' },
    { name: 'b', app: 'client', path: '/b', clicks: ['Siguiente', 'Alta', 'Siguiente'] },
  ]);
  assert.deepEqual(plain.clicks, []);
  assert.deepEqual(stepped.clicks, ['Siguiente', 'Alta', 'Siguiente']);
  assert.throws(() => parseScreens([{ name: 'a', app: 'client', path: '/', clicks: 'Siguiente' }]), /clicks/);
  assert.throws(() => parseScreens([{ name: 'a', app: 'client', path: '/', clicks: [''] }]), /clicks/);
});

test('parseScreens accepts clicks by accessible label for icon-only controls', () => {
  const [screen] = parseScreens([{ name: 'a', app: 'client', path: '/a', clicks: [{ label: 'Abrir menú' }, 'Clientes'] }]);
  assert.deepEqual(screen.clicks, [{ label: 'Abrir menú' }, 'Clientes']);
  assert.throws(() => parseScreens([{ name: 'a', app: 'client', path: '/', clicks: [{ label: '' }] }]), /clicks/);
  assert.throws(() => parseScreens([{ name: 'a', app: 'client', path: '/', clicks: [{ text: 'x' }] }]), /clicks/);
});

test('parseScreens accepts a fill step with its value', () => {
  const clicks = ['Hombre', { fill: 'Edad', value: '999' }];
  const [screen] = parseScreens([{ name: 'a', app: 'client', path: '/a', clicks }]);
  assert.deepEqual(screen.clicks, clicks);
  for (const bad of [{ fill: '', value: 'x' }, { fill: 'Edad' }, { fill: 'Edad', value: 9 }, { fill: 'Edad', value: '9', label: 'x' }]) {
    assert.throws(() => parseScreens([{ name: 'a', app: 'client', path: '/', clicks: [bad] }]), /clicks/);
  }
});

test('parseScreens signs coaches in to the web /admin, not the client app', () => {
  const [owner, assistant] = parseScreens([
    { name: 'panel', app: 'staff', path: '/admin/panel', account: 'coach' },
    { name: 'panel-assistant', app: 'staff', path: '/admin/panel/settings', account: 'assistant' },
  ]);
  assert.equal(owner.account, 'coach');
  assert.equal(assistant.account, 'assistant');
  assert.throws(() => parseScreens([{ name: 'panel', app: 'client', path: '/panel', account: 'coach' }]), /account must be/);
});

test('fillPath replaces placeholders from the seed state', () => {
  assert.equal(
    fillPath('/training/{trainingPlanId}?sessionId={sessionId}', { trainingPlanId: 'abc', sessionId: 'a b' }),
    '/training/abc?sessionId=a%20b',
  );
  assert.equal(fillPath('/plan', {}), '/plan');
  assert.throws(() => fillPath('/nutrition/{nutritionPlanId}', {}), /nutritionPlanId/);
});

test('image names and expected images cover every viewport', () => {
  assert.equal(imageName('hoy', 'mobile'), 'hoy-mobile.png');
  const screens = parseScreens([
    { name: 'hoy', app: 'client', path: '/plan' },
    { name: 'login', app: 'client', path: '/login', account: 'anonymous', viewports: ['mobile'] },
  ]);
  assert.deepEqual(expectedImages(screens), ['hoy-desktop.png', 'hoy-mobile.png', 'login-mobile.png']);
});

test('selectScreens filters by name and rejects unknown names', () => {
  const screens = parseScreens([
    { name: 'a', app: 'client', path: '/a' },
    { name: 'b', app: 'client', path: '/b' },
  ]);
  assert.equal(selectScreens(screens).length, 2);
  assert.deepEqual(selectScreens(screens, ['b']).map((s) => s.name), ['b']);
  assert.throws(() => selectScreens(screens, ['c']), /Unknown screen/);
});

test('a screen can ask for a taller viewport instead of fullPage', () => {
  const [plain, tall] = parseScreens([
    { name: 'a', app: 'staff', path: '/admin' },
    { name: 'b', app: 'staff', path: '/admin/panel/blocks/x/edit', height: 1800 },
  ]);
  assert.equal(plain.height, null);
  assert.deepEqual(viewportFor(plain, 'desktop'), { width: 1440, height: 900 });
  assert.deepEqual(viewportFor(tall, 'desktop'), { width: 1440, height: 1800 });
  assert.deepEqual(viewportFor(tall, 'mobile'), { width: 390, height: 1800 });
  for (const height of [0, 150, 5000, 1200.5, '1200']) {
    assert.throws(() => parseScreens([{ name: 'a', app: 'staff', path: '/admin', height }]), /height/);
  }
});

test('fillText replaces placeholders raw and fails without a value', () => {
  assert.equal(fillText('Ver receta: {name}', { name: 'Tostada de miso y aguacate' }), 'Ver receta: Tostada de miso y aguacate');
  assert.throws(() => fillText('Ver {x}', {}), /No value for \{x\}/);
});

test('parseScreens accepts the runner account of the client app', () => {
  const [screen] = parseScreens([{ name: 'a', app: 'client', path: '/a', account: 'runner' }]);
  assert.equal(screen.account, 'runner');
});

test('parseScreens accepts the demo clients per sport and the coach notice in the client app', () => {
  for (const account of ['demoGym', 'demoPadel', 'demoTrail', 'coachNotice']) {
    const [screen] = parseScreens([{ name: 'a', app: 'client', path: '/a', account }]);
    assert.equal(screen.account, account);
  }
});

test('parseScreens takes an api state only in the client app', () => {
  const [plain, failing] = parseScreens([
    { name: 'a', app: 'client', path: '/plan' },
    { name: 'b', app: 'client', path: '/plan', api: 'error' },
  ]);
  assert.equal(plain.api, null);
  assert.equal(failing.api, 'error');
  assert.throws(() => parseScreens([{ name: 'a', app: 'client', path: '/plan', api: 'slow' }]), /api must be/);
  assert.throws(() => parseScreens([{ name: 'a', app: 'staff', path: '/admin', api: 'error' }]), /api must be/);
});

test('isApiCall and gatePath tell the faked calls from the session gate', () => {
  const base = 'http://localhost:5002';
  assert.equal(isApiCall(`${base}/v1/training-plans/abc`, base), true);
  assert.equal(isApiCall(`${base}/v1/profiles/me`, base), true);
  assert.equal(isApiCall('http://localhost:8090/plan', base), false);
  assert.equal(isApiCall(`${base}/up`, base), false);
  assert.equal(gatePath(`${base}/v1/users/me`), '/v1/users/me');
  assert.equal(gatePath(`${base}/v1/profiles/me`), '/v1/profiles/me');
  assert.equal(gatePath(`${base}/v1/auth/login`), '/v1/auth/login');
  assert.equal(gatePath(`${base}/v1/notices?page=2`), null);
});
