// Keeps real people's data out of the committed screenshots. The dev
// database may hold real accounts (the team's own), and the staff screens
// list every user; only the tool's demo accounts may show their email.

export const DEMO_EMAIL_DOMAIN = 'nutriforma.dev';

// Any email address whose domain is not the demo one. No `g` flag: it is
// handed to Playwright's getByText, which needs a stateless RegExp.
export const PRIVATE_EMAIL_RE = new RegExp(
  // The lookahead rejects only the exact demo domain, not look-alikes such as
  // nutriforma.dev.example.com.
  `[\\w.+-]+@(?!${DEMO_EMAIL_DOMAIN.replace('.', '\\.')}(?![\\w-]|\\.[\\w-]))[\\w-]+(?:\\.[\\w-]+)+`,
);

export function hasPrivateEmail(text) {
  return PRIVATE_EMAIL_RE.test(text);
}
