import { test } from 'node:test';
import assert from 'node:assert/strict';
import { checkManual, findImageRefs } from '../lib/manual.mjs';

test('findImageRefs finds markdown and <img> references into img/', () => {
  const md = [
    '![Hoy](../img/hoy-mobile.png)',
    '![Login](img/login-desktop.png "Login")',
    '<img src="../img/progreso-mobile.png" width="300">',
    '![Externa](https://example.com/foto.png)',
    '![Otra carpeta](../otros/x.png)',
  ].join('\n');
  assert.deepEqual(findImageRefs(md).sort(), ['hoy-mobile.png', 'login-desktop.png', 'progreso-mobile.png']);
});

test('checkManual flags undeclared, uncaptured and stale images', () => {
  const { errors, warnings } = checkManual({
    refsByFile: { 'cliente/hoy.md': ['hoy-mobile.png', 'nope-mobile.png', 'perfil-mobile.png'] },
    expected: ['hoy-mobile.png', 'hoy-desktop.png', 'perfil-mobile.png'],
    existing: ['hoy-mobile.png', 'hoy-desktop.png', 'viejo-mobile.png'],
  });
  assert.equal(errors.length, 3);
  assert.match(errors.join('\n'), /nope-mobile\.png is not produced/);
  assert.match(errors.join('\n'), /perfil-mobile\.png has not been captured/);
  assert.match(errors.join('\n'), /viejo-mobile\.png is not in screens\.json/);
  assert.deepEqual(warnings, ['img/hoy-desktop.png is captured but no chapter shows it']);
});

test('checkManual passes when manual, list and images agree', () => {
  const result = checkManual({
    refsByFile: { 'README.md': ['a-mobile.png'] },
    expected: ['a-mobile.png'],
    existing: ['a-mobile.png'],
  });
  assert.deepEqual(result, { errors: [], warnings: [] });
});
