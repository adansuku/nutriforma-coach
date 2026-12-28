// Resolves a URL path to a page of the Expo Router static export
// (web.output = "static"), including dynamic routes such as
// training/[id].html, which a plain static server answers with 404.
// Pure: receives the list of exported .html files (relative, "/"-separated).

const isDynamic = (seg) => /^\[.+\]$/.test(seg);
const isCatchAll = (seg) => /^\[\.\.\..+\]$/.test(seg);
const isGroup = (seg) => /^\(.+\)$/.test(seg);

function matches(routeSegs, pathSegs) {
  for (let i = 0; i < routeSegs.length; i += 1) {
    const seg = routeSegs[i];
    if (isCatchAll(seg)) return pathSegs.length > i;
    if (i >= pathSegs.length) return false;
    if (!isDynamic(seg) && seg !== pathSegs[i]) return false;
  }
  return routeSegs.length === pathSegs.length;
}

// Lower is more specific: static segments beat [param], which beats [...rest].
function score(routeSegs) {
  return routeSegs.reduce((n, seg) => n + (isCatchAll(seg) ? 100 : isDynamic(seg) ? 1 : 0), 0);
}

// Returns { file, status } — the .html to serve, 404 with +not-found.html
// (or null) when nothing matches.
export function resolveRoute(pathname, htmlFiles) {
  const pathSegs = decodeURIComponent(pathname).split('/').filter(Boolean);
  const routes = htmlFiles
    .filter((f) => !f.split('/').some(isGroup) && !f.startsWith('_') && !f.startsWith('+'))
    .map((file) => {
      const segs = file.replace(/\.html$/, '').split('/');
      if (segs[segs.length - 1] === 'index') segs.pop();
      return { file, segs };
    });
  const candidates = routes.filter((r) => matches(r.segs, pathSegs)).sort((a, b) => score(a.segs) - score(b.segs));
  if (candidates.length) return { file: candidates[0].file, status: 200 };
  return { file: htmlFiles.includes('+not-found.html') ? '+not-found.html' : null, status: 404 };
}
