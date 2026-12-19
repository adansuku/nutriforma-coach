/**
 * @jest-environment node
 */
import ts from 'typescript';

// NUTRI-072: user-facing text comes from t(). Catches JSX text, text props and
// `setError('…')`; the brand name and its monogram are the only exceptions.
// The app has no Node types, so the few calls used are typed here.
declare const __dirname: string;
type Entry = { name: string; isDirectory: () => boolean };
const { readdirSync, readFileSync } = jest.requireActual<{
  readdirSync: (dir: string, options: { withFileTypes: true }) => Entry[];
  readFileSync: (path: string, encoding: 'utf8') => string;
}>('fs');
const { join, relative } = jest.requireActual<{
  join: (...parts: string[]) => string;
  relative: (from: string, to: string) => string;
}>('path');

const SRC = join(__dirname, '..');
const ALLOWED = ['Nutriforma', 'N'];
const TEXT_NAMES = /^(label|title|subtitle|placeholder|accessibilityLabel|accessibilityHint|message)$/;
const DICTIONARY_KEY = /^[\w-]+(\.[\w-]+)+$/;

function sources(dir: string): string[] {
  return readdirSync(dir, { withFileTypes: true }).flatMap((entry) => {
    const path = join(dir, entry.name);
    if (entry.isDirectory()) return entry.name === 'i18n' ? [] : sources(path);
    return /\.tsx?$/.test(path) && !/\.test\./.test(path) ? [path] : [];
  });
}

function literalText(node: ts.Node): string | undefined {
  if (ts.isJsxText(node)) return node.text.trim();
  if (!ts.isStringLiteralLike(node)) return undefined;

  const parent = ts.isJsxExpression(node.parent) ? node.parent.parent : node.parent;
  if (ts.isJsxElement(parent)) return node.text;
  if ((ts.isJsxAttribute(parent) || ts.isPropertyAssignment(parent)) && TEXT_NAMES.test(parent.name.getText())) {
    return node.text;
  }
  if (ts.isCallExpression(parent) && parent.expression.getText() === 'setError') return node.text;
  return undefined;
}

it('has no visible literal outside the dictionary', () => {
  const found: string[] = [];
  for (const file of sources(SRC)) {
    const source = ts.createSourceFile(file, readFileSync(file, 'utf8'), ts.ScriptTarget.Latest, true, ts.ScriptKind.TSX);
    const visit = (node: ts.Node) => {
      const text = literalText(node);
      if (text && /\p{L}/u.test(text) && !DICTIONARY_KEY.test(text) && !ALLOWED.includes(text)) {
        found.push(`${relative(SRC, file)}: ${text}`);
      }
      ts.forEachChild(node, visit);
    };
    visit(source);
  }
  expect(found).toEqual([]);
});
