import { test } from 'node:test';
import assert from 'node:assert/strict';
import { resolveRoute } from '../lib/static-routes.mjs';

const FILES = [
  'index.html',
  'login.html',
  'plan.html',
  'training/[id].html',
  'nutrition/[id].html',
  'docs/[...slug].html',
  'nutrition/today.html',
  '(app)/plan.html',
  '(app)/training/[id].html',
  '+not-found.html',
  '_sitemap.html',
];

test('static pages resolve to their own file', () => {
  assert.deepEqual(resolveRoute('/', FILES), { file: 'index.html', status: 200 });
  assert.deepEqual(resolveRoute('/login', FILES), { file: 'login.html', status: 200 });
  assert.deepEqual(resolveRoute('/plan/', FILES), { file: 'plan.html', status: 200 });
});

test('dynamic segments match one segment, static ones win', () => {
  assert.equal(resolveRoute('/training/abc-123', FILES).file, 'training/[id].html');
  assert.equal(resolveRoute('/nutrition/today', FILES).file, 'nutrition/today.html');
  assert.equal(resolveRoute('/nutrition/xyz', FILES).file, 'nutrition/[id].html');
  assert.equal(resolveRoute('/training/a/b', FILES).status, 404);
});

test('catch-all segments match the rest of the path', () => {
  assert.equal(resolveRoute('/docs/a/b/c', FILES).file, 'docs/[...slug].html');
  assert.equal(resolveRoute('/docs', FILES).status, 404);
});

test('group folders, sitemap and not-found are never served directly', () => {
  assert.deepEqual(resolveRoute('/(app)/plan', FILES), { file: '+not-found.html', status: 404 });
  assert.equal(resolveRoute('/_sitemap', FILES).status, 404);
  assert.deepEqual(resolveRoute('/missing', ['index.html']), { file: null, status: 404 });
});
