// Pure helpers for the declarative screen list (screens.json).
// No Playwright or filesystem access here, so they are unit-testable.
import { parsePdfSpec } from './pdf-page.mjs';

export const APPS = ['client', 'staff'];
export const VIEWPORTS = {
  desktop: { width: 1440, height: 900, deviceScaleFactor: 1, isMobile: false, hasTouch: false },
  mobile: { width: 390, height: 844, deviceScaleFactor: 2, isMobile: true, hasTouch: true },
};
// Who is signed in when the screen is captured. The web /admin takes staff
// accounts and organization members (NUTRI-073): `coach` (owner of the demo
// organization) and `assistant` sign in there and land on /admin/panel, like
// `demoOwner`, the owner of the `demo:seed` organization (NUTRI-065), and
// `demoCoach`, its coach Pablo Ibáñez, who has the client Carla Núñez.
export const ACCOUNTS = {
  client: ['athlete', 'newcomer', 'coached', 'planned', 'runner', 'anonymous'],
  staff: ['admin', 'coach', 'assistant', 'demoOwner', 'demoCoach', 'anonymous'],
};

const NAME_RE = /^[a-z0-9]+(-[a-z0-9]+)*$/;

// A click is a visible text (exact match), { label } for an icon-only control,
// matched by its accessible name (aria-label), or { fill, value } to type into
// the input with that accessible name.
function isClick(c) {
  if (typeof c === 'string') return c !== '';
  if (!c || typeof c !== 'object') return false;
  const keys = Object.keys(c);
  const named = (name) => typeof name === 'string' && name !== '';
  if ('fill' in c) return named(c.fill) && typeof c.value === 'string' && keys.length === 2;
  return named(c.label) && keys.length === 1;
}

// Validates and normalises the raw screen list. Throws one error listing
// every problem, so a broken screens.json is fixed in a single pass.
export function parseScreens(raw) {
  if (!Array.isArray(raw)) throw new Error('screens.json must be an array');
  const errors = [];
  const seen = new Set();
  const screens = raw.map((s, i) => {
    const where = `screen #${i}${s && s.name ? ` (${s.name})` : ''}`;
    if (!s || typeof s !== 'object') {
      errors.push(`${where}: must be an object`);
      return null;
    }
    if (typeof s.name !== 'string' || !NAME_RE.test(s.name)) errors.push(`${where}: name must be kebab-case`);
    else if (seen.has(s.name)) errors.push(`${where}: duplicated name`);
    else seen.add(s.name);
    if (!APPS.includes(s.app)) errors.push(`${where}: app must be one of ${APPS.join(', ')}`);
    if (typeof s.path !== 'string' || !s.path.startsWith('/')) errors.push(`${where}: path must start with /`);
    const account = s.account ?? (s.app === 'staff' ? 'admin' : 'athlete');
    if (APPS.includes(s.app) && !ACCOUNTS[s.app].includes(account)) {
      errors.push(`${where}: account must be one of ${ACCOUNTS[s.app].join(', ')}`);
    }
    const viewports = s.viewports ?? Object.keys(VIEWPORTS);
    if (!Array.isArray(viewports) || viewports.length === 0 || viewports.some((v) => !VIEWPORTS[v])) {
      errors.push(`${where}: viewports must be a non-empty subset of ${Object.keys(VIEWPORTS).join(', ')}`);
    }
    if (s.waitFor !== undefined && (typeof s.waitFor !== 'string' || s.waitFor === '')) {
      errors.push(`${where}: waitFor must be a non-empty string`);
    }
    if (s.clicks !== undefined && (!Array.isArray(s.clicks) || !s.clicks.every(isClick))) {
      errors.push(`${where}: clicks must be a list of non-empty texts, { "label": "..." } or { "fill": "...", "value": "..." }`);
    }
    if (s.height !== undefined && (!Number.isInteger(s.height) || s.height < 200 || s.height > 4000)) {
      errors.push(`${where}: height must be an integer between 200 and 4000`);
    }
    if (s.scrollTo !== undefined && (typeof s.scrollTo !== 'string' || s.scrollTo === '')) {
      errors.push(`${where}: scrollTo must be a non-empty string`);
    }
    const pdf = parsePdfSpec(s.pdf);
    errors.push(...pdf.errors.map((e) => `${where}: ${e}`));
    return {
      name: s.name,
      app: s.app,
      path: s.path,
      account,
      viewports,
      waitFor: s.waitFor,
      clicks: s.clicks ?? [],
      fullPage: s.fullPage ?? false,
      height: s.height ?? null,
      scrollTo: s.scrollTo ?? null,
      pdf: pdf.spec,
      description: s.description ?? '',
    };
  });
  if (errors.length) throw new Error(`Invalid screens.json:\n- ${errors.join('\n- ')}`);
  return screens;
}

// Replaces {placeholders} in a path with values from the seed state.
export function fillPath(path, state) {
  return path.replace(/\{(\w+)\}/g, (_, key) => {
    const value = state[key];
    if (value === undefined || value === null || value === '') {
      throw new Error(`No value for {${key}} in the seed state (path ${path})`);
    }
    return encodeURIComponent(String(value));
  });
}

// Same for the text of a click or a fill: {placeholders} come raw (no URL encoding).
export function fillText(text, state) {
  return text.replace(/\{(\w+)\}/g, (_, key) => {
    const value = state[key];
    if (value === undefined || value === null || value === '') throw new Error(`No value for {${key}} in the seed state (text ${text})`);
    return String(value);
  });
}

// Viewport of a screen: the preset, with the screen's own height if it has
// one (a tall editor whose sticky bar would float mid-image with fullPage).
export function viewportFor(screen, viewport) {
  const preset = VIEWPORTS[viewport];
  return { width: preset.width, height: screen.height ?? preset.height };
}

export function imageName(screenName, viewport) {
  return `${screenName}-${viewport}.png`;
}

// Every image file the screen list produces.
export function expectedImages(screens) {
  return screens.flatMap((s) => s.viewports.map((v) => imageName(s.name, v)));
}

// Keeps only the screens named in `only` (all when empty). Unknown names fail.
export function selectScreens(screens, only = []) {
  if (only.length === 0) return screens;
  const unknown = only.filter((n) => !screens.some((s) => s.name === n));
  if (unknown.length) throw new Error(`Unknown screen(s): ${unknown.join(', ')}`);
  return screens.filter((s) => only.includes(s.name));
}
