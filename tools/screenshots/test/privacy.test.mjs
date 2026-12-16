import { test } from 'node:test';
import assert from 'node:assert/strict';
import { PRIVATE_EMAIL_RE, hasPrivateEmail } from '../lib/privacy.mjs';

test('real email addresses are private', () => {
  assert.ok(hasPrivateEmail('someone@gmail.com'));
  assert.ok(hasPrivateEmail('Email: first.last+tag@company.co.uk'));
  assert.ok(hasPrivateEmail('x@nutriforma.dev.evil.com'));
});

test('demo accounts and plain text are not private', () => {
  assert.ok(!hasPrivateEmail('manual.cliente@nutriforma.dev'));
  assert.ok(!hasPrivateEmail('admin@nutriforma.dev'));
  assert.ok(!hasPrivateEmail('Laura Martín · FREE'));
});

test('the pattern is stateless (safe to reuse in Playwright locators)', () => {
  assert.equal(PRIVATE_EMAIL_RE.global, false);
  assert.ok(hasPrivateEmail('a@b.com'));
  assert.ok(hasPrivateEmail('a@b.com'));
});
