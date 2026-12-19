import { test } from 'node:test';
import assert from 'node:assert/strict';
import { chromium } from 'playwright';
import { parsePdfSpec, pdfViewerHtml, renderPdfPage } from '../lib/pdf-page.mjs';
import { parseScreens } from '../lib/screens.mjs';

test('parsePdfSpec defaults to the first page and validates the rest', () => {
  assert.deepEqual(parsePdfSpec(undefined), { spec: null, errors: [] });
  assert.deepEqual(parsePdfSpec({ link: '#open' }).spec, { link: '#open', page: 1 });
  assert.deepEqual(parsePdfSpec({ link: '#open', page: 2 }).spec, { link: '#open', page: 2 });
  assert.match(parsePdfSpec({ page: 1 }).errors.join(), /pdf\.link/);
  assert.match(parsePdfSpec({ link: '#a', page: 0 }).errors.join(), /pdf\.page/);
  assert.match(parsePdfSpec({ link: '#a', zoom: 2 }).errors.join(), /unknown keys: zoom/);
  assert.match(parsePdfSpec('x').errors.join(), /must be an object/);
});

test('pdfViewerHtml asks for the page and scale given', () => {
  const html = pdfViewerHtml({ pageNumber: 3, scale: 2 });
  assert.match(html, /getPage\(3\)/);
  assert.match(html, /scale: 2/);
  assert.match(html, /dataset\.ready/);
});

test('parseScreens carries pdf and scrollTo, and rejects bad ones', () => {
  const [screen] = parseScreens([{ name: 'a', app: 'staff', path: '/admin', account: 'demoCoach', pdf: { link: '#open' }, scrollTo: 'Abrir' }]);
  assert.deepEqual(screen.pdf, { link: '#open', page: 1 });
  assert.equal(screen.scrollTo, 'Abrir');
  const [plain] = parseScreens([{ name: 'a', app: 'client', path: '/' }]);
  assert.equal(plain.pdf, null);
  assert.equal(plain.scrollTo, null);
  assert.throws(() => parseScreens([{ name: 'a', app: 'client', path: '/', pdf: { page: 1 } }]), /pdf\.link/);
  assert.throws(() => parseScreens([{ name: 'a', app: 'client', path: '/', scrollTo: '' }]), /scrollTo/);
});

// A one-page PDF written by hand (no PDF library): needs Chromium, skipped without it.
function tinyPdf() {
  const objects = [
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 200 100] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>',
    null,
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
  ];
  const stream = 'BT /F1 24 Tf 20 40 Td (Plan) Tj ET';
  objects[3] = `<< /Length ${stream.length} >>\nstream\n${stream}\nendstream`;
  let body = '%PDF-1.4\n';
  const offsets = objects.map((object, i) => {
    const at = body.length;
    body += `${i + 1} 0 obj\n${object}\nendobj\n`;
    return at;
  });
  const xref = body.length;
  body += `xref\n0 ${objects.length + 1}\n0000000000 65535 f \n`;
  body += offsets.map((o) => `${String(o).padStart(10, '0')} 00000 n \n`).join('');
  body += `trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\nstartxref\n${xref}\n%%EOF`;
  return Buffer.from(body, 'latin1');
}

test('renderPdfPage draws a page as a PNG', async (t) => {
  const browser = await chromium.launch().catch(() => null);
  if (!browser) return t.skip('Chromium is not installed');
  try {
    const png = await renderPdfPage(browser, tinyPdf(), { pageNumber: 1, scale: 1 });
    assert.deepEqual([...png.subarray(0, 4)], [0x89, 0x50, 0x4e, 0x47]);
    // 200 x 100 pt at scale 1
    assert.equal(png.readUInt32BE(16), 200);
    assert.equal(png.readUInt32BE(20), 100);
    await assert.rejects(renderPdfPage(browser, tinyPdf(), { pageNumber: 2 }), /Could not draw the PDF/);
  } finally {
    await browser.close();
  }
});
