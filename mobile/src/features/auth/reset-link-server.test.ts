declare const __dirname: string;
const { readFileSync } = jest.requireActual<{ readFileSync: (path: string, encoding: 'utf8') => string }>('fs');

// The query string of the emailed link is a live credential, and that of
// /forgot-password an email address (NUTRI-033).
describe('web server of the password reset link', () => {
  const conf = readFileSync(`${__dirname}/../../../nginx.conf`, 'utf8');
  const [, pattern = '(?!)', location = ''] = /location ~ (\S*password_page\S*) \{([^}]*)\}/.exec(conf) ?? [];

  it.each(['/reset-password', '/reset-password/', '/reset-password.html', '/forgot-password'])('covers %s', (path) => {
    expect(path).toMatch(new RegExp(pattern));
  });

  it('does not log the request to the link', () => {
    expect(location).toMatch(/^\s*access_log off;$/m);
  });

  it("keeps the token out of the Referer of the page's own requests, which are logged", () => {
    expect(location).toMatch(/^\s*add_header Referrer-Policy "strict-origin";$/m);
  });

  it('serves the static page of the route', () => {
    expect(location).toMatch(/^\s*try_files \/\$password_page\.html \/index\.html;$/m);
  });
});
