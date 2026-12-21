// Date helpers for typed dates (goal form, acceptance date): the athlete reads
// and types dates in the order of the current locale, the API speaks ISO
// (YYYY-MM-DD). The order comes from the dictionary (`common.dateFormat`,
// e.g. "DD/MM/YYYY"), so a new locale brings its own without code changes.
import { t } from '@/i18n';

export type DateCheck = 'ok' | 'invalid' | 'past';

type Part = 'DD' | 'MM' | 'YYYY';

/** Parts of the locale's numeric date, in order, and the separator it prints. */
function dateFormat(): { order: Part[]; separator: string } {
  const pattern = t('common.dateFormat');
  const order = pattern.match(/DD|MM|YYYY/g) as Part[] | null;
  const separator = pattern.replace(/DD|MM|YYYY/g, '').charAt(0) || '/';
  const valid = order && order.length === 3 && new Set(order).size === 3;

  return valid ? { order, separator } : { order: ['DD', 'MM', 'YYYY'], separator: '/' };
}

export function todayIso(now: Date = new Date()): string {
  return toIso(now.getFullYear(), now.getMonth() + 1, now.getDate());
}

function toIso(year: number, month: number, day: number): string {
  return `${year}-${String(month).padStart(2, '0')}-${String(day).padStart(2, '0')}`;
}

// "15/06/2027" (also with - or .) -> "2027-06-15" in the locale's order; null
// when it is not a real date.
export function parseDisplayDate(text: string): string | null {
  const pieces = text.trim().split(/[/.-]/);
  if (pieces.length !== 3) return null;

  const { order } = dateFormat();
  const value: Record<Part, string> = { DD: '', MM: '', YYYY: '' };
  order.forEach((part, index) => {
    value[part] = pieces[index];
  });
  if (!/^\d{1,2}$/.test(value.DD) || !/^\d{1,2}$/.test(value.MM) || !/^\d{4}$/.test(value.YYYY)) return null;

  const [day, month, year] = [Number(value.DD), Number(value.MM), Number(value.YYYY)];
  const date = new Date(year, month - 1, day);
  const real = date.getFullYear() === year && date.getMonth() === month - 1 && date.getDate() === day;

  return real ? toIso(year, month, day) : null;
}

// "2027-06-15" -> "15/06/2027" in the locale's order.
export function formatDisplayDate(iso: string): string {
  const [year, month, day] = iso.slice(0, 10).split('-');
  const value: Record<Part, string> = { DD: day, MM: month, YYYY: year };
  const { order, separator } = dateFormat();

  return order.map((part) => value[part]).join(separator);
}

// Example for placeholders and help text: 15 June of next year, always ahead.
export function exampleDate(now: Date = new Date()): string {
  return formatDisplayDate(toIso(now.getFullYear() + 1, 6, 15));
}

// The target must be strictly after today.
export function checkDate(text: string, now: Date = new Date()): DateCheck {
  const iso = parseDisplayDate(text);
  if (!iso) return 'invalid';

  return iso > todayIso(now) ? 'ok' : 'past';
}
