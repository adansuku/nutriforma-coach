// Checks that the manual chapters, screens.json and docs/manual/img agree:
// every image a chapter shows is declared and captured, and no stale image
// is left behind. Exits 1 on errors; unused captures are only warnings.
import { readdir, readFile } from 'node:fs/promises';
import { join, relative } from 'node:path';
import { fileURLToPath } from 'node:url';
import { checkManual, findImageRefs } from './lib/manual.mjs';
import { expectedImages, parseScreens } from './lib/screens.mjs';

const MANUAL_DIR = fileURLToPath(new URL('../../docs/manual/', import.meta.url));
const IMG_DIR = join(MANUAL_DIR, 'img');

async function markdownFiles(dir) {
  const entries = await readdir(dir, { withFileTypes: true });
  const nested = await Promise.all(
    entries.map((e) => {
      const path = join(dir, e.name);
      if (e.isDirectory()) return e.name === 'img' ? [] : markdownFiles(path);
      return e.name.endsWith('.md') ? [path] : [];
    }),
  );
  return nested.flat();
}

const screens = parseScreens(JSON.parse(await readFile(new URL('./screens.json', import.meta.url), 'utf8')));
const refsByFile = {};
for (const file of await markdownFiles(MANUAL_DIR)) {
  refsByFile[relative(MANUAL_DIR, file)] = findImageRefs(await readFile(file, 'utf8'));
}
const existing = (await readdir(IMG_DIR).catch(() => [])).filter((f) => f.endsWith('.png'));
const { errors, warnings } = checkManual({ refsByFile, expected: expectedImages(screens), existing });

for (const w of warnings) console.warn(`warning: ${w}`);
if (errors.length) {
  console.error(`Manual check failed:\n- ${errors.join('\n- ')}`);
  process.exit(1);
}
console.log(`Manual check OK: ${Object.keys(refsByFile).length} chapter(s), ${existing.length} image(s).`);
