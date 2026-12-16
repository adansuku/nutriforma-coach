// Pure helpers that keep the manual (docs/manual/**/*.md) and the screen
// list in sync: every image a chapter shows must be produced by screens.json.

// Image references (markdown or <img>) that point into the manual img/ folder.
export function findImageRefs(markdown) {
  const refs = new Set();
  const patterns = [/!\[[^\]]*\]\(([^)\s]+)(?:\s+"[^"]*")?\)/g, /<img[^>]*\ssrc=["']([^"']+)["']/g];
  for (const re of patterns) {
    for (const m of markdown.matchAll(re)) {
      const match = m[1].match(/(?:^|\/)img\/([^/]+\.png)$/);
      if (match) refs.add(match[1]);
    }
  }
  return [...refs];
}

// refsByFile: { 'cliente/hoy.md': ['hoy-mobile.png'] }
// expected:   images screens.json produces
// existing:   PNG files present in docs/manual/img
export function checkManual({ refsByFile, expected, existing }) {
  const errors = [];
  const warnings = [];
  const expectedSet = new Set(expected);
  const existingSet = new Set(existing);
  const referenced = new Set();

  for (const [file, refs] of Object.entries(refsByFile)) {
    for (const ref of refs) {
      referenced.add(ref);
      if (!expectedSet.has(ref)) errors.push(`${file}: img/${ref} is not produced by screens.json`);
      else if (!existingSet.has(ref)) errors.push(`${file}: img/${ref} has not been captured yet (run tools/screenshots/run.sh)`);
    }
  }
  for (const img of existing) {
    if (!expectedSet.has(img)) errors.push(`img/${img} is not in screens.json (stale image: remove it)`);
  }
  for (const img of expected) {
    if (!referenced.has(img)) warnings.push(`img/${img} is captured but no chapter shows it`);
  }
  return { errors, warnings };
}
