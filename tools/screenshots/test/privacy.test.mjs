import { test } from 'node:test';
import assert from 'node:assert/strict';
import { PRIVATE_EMAIL_RE, hasPrivateEmail } from '../lib/privacy.mjs';

test('real email addresses are private', () => {
  assert.ok(hasPrivateEmail('someone@gmail.com'));
  assert.ok(hasPrivateEmail('Email: first.last+tag@company.co.uk'));
  assert.ok(hasPrivateEmail('x@nutriforma.dev.evil.com'));
  assert.ok(hasPrivateEmail('x@nutriforma.devx.com'));
  assert.ok(hasPrivateEmail('x@other.nutriforma.dev'));
  assert.ok(hasPrivateEmail('x@demo.nutriforma.dev.evil.com'));
});

test('demo accounts and plain text are not private', () => {
  assert.ok(!hasPrivateEmail('manual.cliente@nutriforma.dev'));
  assert.ok(!hasPrivateEmail('admin@nutriforma.dev'));
  assert.ok(!hasPrivateEmail('owner@demo.nutriforma.dev'));
  assert.ok(!hasPrivateEmail('Laura Martín · FREE'));
  // Text of a whole card: the email runs into the next label.
  assert.ok(!hasPrivateEmail('Laura Martínmanual.cliente@nutriforma.devGratis'));
});

test('the pattern is stateless (safe to reuse in Playwright locators)', () => {
  assert.equal(PRIVATE_EMAIL_RE.global, false);
  assert.ok(hasPrivateEmail('a@b.com'));
  assert.ok(hasPrivateEmail('a@b.com'));
});
