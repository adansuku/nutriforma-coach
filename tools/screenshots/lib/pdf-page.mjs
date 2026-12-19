// Renders one page of a PDF to a PNG for the manual (NUTRI-039). Headless
// Chromium has no PDF viewer, so the page is drawn with pdfjs-dist (a
// devDependency, plain JavaScript: no system package, works on Linux and
// macOS) on a canvas inside a throwaway page that Playwright serves from
// memory. The pure helpers are unit-tested; renderPdfPage needs a browser.
import { readFile } from 'node:fs/promises';
import { createRequire } from 'node:module';

const ORIGIN = 'http://pdf.local';
const require = createRequire(import.meta.url);

// Validates the `pdf` entry of a screen: { link, page? }.
// `link` is the CSS selector of the anchor that opens the PDF.
export function parsePdfSpec(raw) {
  if (raw === undefined) return { spec: null, errors: [] };
  const errors = [];
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) return { spec: null, errors: ['pdf must be an object'] };
  const { link, page = 1, ...rest } = raw;
  if (typeof link !== 'string' || link === '') errors.push('pdf.link must be a non-empty CSS selector');
  if (!Number.isInteger(page) || page < 1) errors.push('pdf.page must be an integer from 1');
  if (Object.keys(rest).length) errors.push(`pdf has unknown keys: ${Object.keys(rest).join(', ')}`);
  return { spec: errors.length ? null : { link, page }, errors };
}

// Page that draws `pageNumber` of /doc.pdf at `scale` and flags `data-ready`.
export function pdfViewerHtml({ pageNumber = 1, scale = 1.5 } = {}) {
  return `<!doctype html>
<html><body style="margin:0;background:#fff"><canvas id="page"></canvas>
<script type="module">
  import * as pdfjs from '${ORIGIN}/pdf.mjs';
  pdfjs.GlobalWorkerOptions.workerSrc = '${ORIGIN}/pdf.worker.mjs';
  try {
    const doc = await pdfjs.getDocument('${ORIGIN}/doc.pdf').promise;
    const page = await doc.getPage(${Number(pageNumber)});
    const viewport = page.getViewport({ scale: ${Number(scale)} });
    const canvas = document.getElementById('page');
    canvas.width = viewport.width;
    canvas.height = viewport.height;
    await page.render({ canvasContext: canvas.getContext('2d'), viewport }).promise;
    document.body.dataset.pages = String(doc.numPages);
    document.body.dataset.ready = 'true';
  } catch (error) {
    document.body.dataset.error = String(error && error.message || error);
  }
</script></body></html>`;
}

// PNG (Buffer) of one page of `pdfBytes`, drawn in a fresh context of `browser`.
export async function renderPdfPage(browser, pdfBytes, { pageNumber = 1, scale = 1.5 } = {}) {
  const files = {
    '/pdf.mjs': require.resolve('pdfjs-dist/build/pdf.mjs'),
    '/pdf.worker.mjs': require.resolve('pdfjs-dist/build/pdf.worker.mjs'),
  };
  const context = await browser.newContext({ viewport: { width: 1000, height: 1400 }, deviceScaleFactor: 1 });
  try {
    await context.route(`${ORIGIN}/**`, async (route) => {
      const { pathname } = new URL(route.request().url());
      if (pathname === '/') return route.fulfill({ contentType: 'text/html', body: pdfViewerHtml({ pageNumber, scale }) });
      if (pathname === '/doc.pdf') return route.fulfill({ contentType: 'application/pdf', body: Buffer.from(pdfBytes) });
      if (files[pathname]) return route.fulfill({ contentType: 'text/javascript', body: await readFile(files[pathname]) });
      return route.fulfill({ status: 404, body: '' });
    });
    const page = await context.newPage();
    await page.goto(`${ORIGIN}/`);
    await page.waitForSelector('body[data-ready], body[data-error]', { timeout: 20_000 });
    const error = await page.evaluate(() => document.body.dataset.error);
    if (error) throw new Error(`Could not draw the PDF: ${error}`);
    return await page.locator('#page').screenshot();
  } finally {
    await context.close();
  }
}
