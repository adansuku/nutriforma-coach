// The link of the password reset email, as the user gets it (NUTRI-033).
import { spawnSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { CLIENT_BASE } from './env.mjs';

const repo = fileURLToPath(new URL('../../../', import.meta.url));
const script = readFileSync(new URL('./reset-link.rb', import.meta.url), 'utf8');

// Shell command, from the root of the repository, for `rails runner` in the
// backend under test (same RAILS_ENV and database). APP_WEB_URL is the origin
// of the email's link.
const RUNNER =
  process.env.E2E_RAILS_RUNNER ?? `bin/dev exec -T -e APP_WEB_URL=${CLIENT_BASE} web bin/rails runner`;

export function emailedResetLink(email) {
  const run = spawnSync(`${RUNNER} - '${email}'`, {
    shell: true,
    cwd: repo,
    env: { ...process.env, APP_WEB_URL: CLIENT_BASE },
    input: script,
    encoding: 'utf8',
    timeout: 90_000,
  });
  const link = run.stdout?.match(/https?:\/\/\S+\/reset-password\?\S+/)?.[0];
  if (!link) throw new Error(`no reset link for ${email}: ${run.error ?? run.stderr}\n${run.stdout}`);
  return link;
}
