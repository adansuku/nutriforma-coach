// Pure helpers for typed values (NUTRI-113, A46, A49, C2): dates and times are
// typed with a numeric keyboard and the separators appear on their own;
// decimals accept a comma or a dot and are shown with the locale's mark.
import { t } from '@/i18n';

const digitsOf = (text: string) => text.replace(/\D/g, '');

/**
 * Groups `digits` by `sizes`, putting `separator` only between a full group
 * and a following digit, so deleting never leaves a dangling separator.
 */
function group(digits: string, sizes: number[], separator: string): string {
  const parts: string[] = [];
  let rest = digits;
  for (const size of sizes) {
    if (!rest) break;
    parts.push(rest.slice(0, size));
    rest = rest.slice(size);
  }
  return parts.join(separator);
}

/** Group sizes and separator of the locale's numeric date (`common.dateFormat`). */
function dateGroups(): { sizes: number[]; separator: string } {
  const pattern = t('common.dateFormat');
  const tokens = pattern.match(/DD|MM|YYYY/g);
  const separator = pattern.replace(/DD|MM|YYYY/g, '').charAt(0) || '/';
  if (!tokens || tokens.length !== 3) return { sizes: [2, 2, 4], separator: '/' };
  return { sizes: tokens.map((token) => token.length), separator };
}

/**
 * Date as typed: `150620` → `15/06/20`, `15062027` → `15/06/2027`. Anything
 * that is not a digit is dropped first, so pasting `15-06-2027` also works.
 */
export function maskDate(text: string): string {
  const { sizes, separator } = dateGroups();
  const max = sizes.reduce((sum, size) => sum + size, 0);
  return group(digitsOf(text).slice(0, max), sizes, separator);
}

/** Time as typed (24 h): `0830` → `08:30`, `8` → `8`. */
export function maskTime(text: string): string {
  return group(digitsOf(text).slice(0, 4), [2, 2], ':');
}

/** Number of decimals a step implies: 0.1 → 1, 0.25 → 2, 1 → 0. */
export function decimalsOf(step: number): number {
  const [, fraction = ''] = String(step).split('.');
  return fraction.length;
}

/**
 * Keeps what a decimal field may hold while typing: digits and one decimal
 * mark (comma or dot, as typed), at most `decimals` digits after it.
 */
export function sanitizeDecimal(text: string, decimals: number): string {
  const cleaned = text.replace(/[^\d.,]/g, '');
  const mark = cleaned.search(/[.,]/);
  if (mark === -1) return cleaned;
  if (decimals === 0) return cleaned.slice(0, mark);
  const whole = cleaned.slice(0, mark);
  const fraction = cleaned.slice(mark + 1).replace(/[.,]/g, '').slice(0, decimals);
  return `${whole}${cleaned.charAt(mark)}${fraction}`;
}

/** `81,5` or `81.5` → 81.5; empty or not a number → null. `81,` → 81. */
export function parseDecimal(text: string): number | null {
  const normalized = text.trim().replace(',', '.');
  if (!/^\d+(\.\d*)?$|^\.\d+$/.test(normalized)) return null;
  const value = Number(normalized);
  return Number.isFinite(value) ? value : null;
}

/** 81.5 → `81,5`; whole numbers without decimals (81 → `81`). */
export function formatDecimal(value: number, decimals: number): string {
  const rounded = Number(value.toFixed(decimals));
  return String(rounded).replace('.', t('common.decimalSeparator'));
}
