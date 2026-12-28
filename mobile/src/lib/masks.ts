// Pure helpers for typed values (NUTRI-113, A46, A49, C2): dates and times are
// typed with a numeric keyboard and the separators appear on their own;
// decimals accept a comma or a dot and are shown with the locale's mark.
import { t } from '@/i18n';

type Group = {
  size: number;
  /**
   * A first digit above this one can only be a one-digit value (day 4–9,
   * month 2–9, hour 3–9): it gets its leading zero and the group closes.
   */
  padAbove?: string;
};

/**
 * Splits what was typed into `groups`, keeping the separator only between a
 * closed group and a following digit, so deleting never leaves it dangling.
 * A separator typed after a short group (`5/`, `8:`) closes it with a leading
 * zero, so `5/6/2027` still reads as 05/06/2027 on a hardware keyboard or a
 * paste; any other non-digit is dropped.
 */
function maskGroups(text: string, groups: Group[], separator: string): string {
  const closed: string[] = [];
  let open = '';
  const close = (value: string) => {
    closed.push(value.padStart(groups[closed.length].size, '0'));
    open = '';
  };

  for (const char of text) {
    if (closed.length === groups.length) break;
    const group = groups[closed.length];
    const isLast = closed.length === groups.length - 1;
    if (!/\d/.test(char)) {
      if (open && !isLast) close(open);
      continue;
    }
    if (!open && group.padAbove !== undefined && char > group.padAbove) {
      close(char);
      continue;
    }
    open += char;
    if (open.length === group.size) close(open);
  }

  return [...closed, ...(open ? [open] : [])].join(separator);
}

/** First digit above which a date part can only be one digit. */
const DATE_PAD: Record<string, string | undefined> = { DD: '3', MM: '1' };

/** Groups and separator of the locale's numeric date (`common.dateFormat`). */
function dateGroups(): { groups: Group[]; separator: string } {
  const pattern = t('common.dateFormat');
  const tokens = pattern.match(/DD|MM|YYYY/g);
  const separator = pattern.replace(/DD|MM|YYYY/g, '').charAt(0) || '/';
  const order = tokens && tokens.length === 3 ? tokens : ['DD', 'MM', 'YYYY'];
  return {
    groups: order.map((token) => ({ size: token.length, padAbove: DATE_PAD[token] })),
    separator: tokens && tokens.length === 3 ? separator : '/',
  };
}

/**
 * Date as typed: `150620` → `15/06/20`, `15062027` → `15/06/2027`, `5` →
 * `05` (no day starts with 5), `5/6/2027` → `05/06/2027`. Pasting
 * `15-06-2027` also works.
 */
export function maskDate(text: string): string {
  const { groups, separator } = dateGroups();
  return maskGroups(text, groups, separator);
}

/** Time as typed (24 h): `0830` → `08:30`, `830` → `08:30`, `2` → `2`. */
export function maskTime(text: string): string {
  return maskGroups(text, [{ size: 2, padAbove: '2' }, { size: 2 }], ':');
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
