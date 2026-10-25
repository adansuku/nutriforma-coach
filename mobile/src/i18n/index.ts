import { es } from './es';

export type Locale = 'es';
export type Key = keyof typeof es;

const dictionaries: Record<Locale, Record<string, string>> = { es };

/**
 * Translate a UI string. A missing key returns the key itself so tests fail
 * loudly instead of inventing text at runtime.
 */
export function t(key: Key, params?: Record<string, string | number>): string {
  const template = dictionaries.es[key] ?? key;
  if (!params) return template;

  return template.replace(/\{(\w+)\}/g, (match, name: string) =>
    name in params ? String(params[name]) : match,
  );
}
