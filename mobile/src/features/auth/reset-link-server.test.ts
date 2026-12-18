declare const __dirname: string;
const { readFileSync } = jest.requireActual<{ readFileSync: (path: string, encoding: 'utf8') => string }>('fs');

// The query string of the emailed link is a live credential (NUTRI-033).
describe('web server of the password reset link', () => {
  const conf = readFileSync(`${__dirname}/../../../nginx.conf`, 'utf8');
  const location = /location = \/reset-password \{([^}]*)\}/.exec(conf)?.[1] ?? '';

  it('does not log the request to the link', () => {
    expect(location).toMatch(/^\s*access_log off;$/m);
  });

  it("keeps the token out of the Referer of the page's own requests, which are logged", () => {
    expect(location).toMatch(/^\s*add_header Referrer-Policy "strict-origin";$/m);
  });

  it('serves the static page of the route', () => {
    expect(location).toMatch(/^\s*try_files \/reset-password\.html \/index\.html;$/m);
  });
});
