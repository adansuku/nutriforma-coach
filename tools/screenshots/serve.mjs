// Minimal static server for the Expo web export (mobile/dist) that also
// resolves dynamic routes. Usage: node serve.mjs <dist dir> <port>
import { createServer } from 'node:http';
import { readdir, readFile, stat } from 'node:fs/promises';
import { extname, join, normalize, relative, sep } from 'node:path';
import { resolveRoute } from './lib/static-routes.mjs';

const [dist, port = '8090'] = process.argv.slice(2);
if (!dist) {
  console.error('Usage: node serve.mjs <dist dir> <port>');
  process.exit(1);
}

const TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
  '.ttf': 'font/ttf',
  '.woff': 'font/woff',
  '.woff2': 'font/woff2',
  '.map': 'application/json',
};

async function htmlFiles(dir) {
  const entries = await readdir(dir, { recursive: true });
  return entries.filter((f) => f.endsWith('.html')).map((f) => f.split(sep).join('/'));
}

const pages = await htmlFiles(dist);

createServer(async (req, res) => {
  const { pathname } = new URL(req.url, 'http://localhost');
  // Real files (bundles, fonts, images) are served as they are.
  const filePath = normalize(join(dist, decodeURIComponent(pathname)));
  if (!relative(dist, filePath).startsWith('..')) {
    const info = await stat(filePath).catch(() => null);
    if (info?.isFile()) {
      res.writeHead(200, { 'Content-Type': TYPES[extname(filePath)] ?? 'application/octet-stream' });
      res.end(await readFile(filePath));
      return;
    }
  }
  const { file, status } = resolveRoute(pathname, pages);
  res.writeHead(status, { 'Content-Type': TYPES['.html'] });
  res.end(file ? await readFile(join(dist, file)) : 'Not Found');
}).listen(Number(port), () => console.log(`Serving ${dist} on http://localhost:${port}`));
