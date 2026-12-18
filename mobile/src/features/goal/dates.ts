// Date helpers for the goal form: the athlete types day/month/year, the API
// speaks ISO (YYYY-MM-DD).

export type DateCheck = 'ok' | 'invalid' | 'past';

export function todayIso(now: Date = new Date()): string {
  return toIso(now.getFullYear(), now.getMonth() + 1, now.getDate());
}

function toIso(year: number, month: number, day: number): string {
  return `${year}-${String(month).padStart(2, '0')}-${String(day).padStart(2, '0')}`;
}

// "15/06/2027" (also with - or .) -> "2027-06-15"; null when it is not a real date.
export function parseDisplayDate(text: string): string | null {
  const match = /^(\d{1,2})[/.-](\d{1,2})[/.-](\d{4})$/.exec(text.trim());
  if (!match) return null;

  const [day, month, year] = [Number(match[1]), Number(match[2]), Number(match[3])];
  const date = new Date(year, month - 1, day);
  const real = date.getFullYear() === year && date.getMonth() === month - 1 && date.getDate() === day;

  return real ? toIso(year, month, day) : null;
}

// "2027-06-15" -> "15/06/2027"
export function formatDisplayDate(iso: string): string {
  const [year, month, day] = iso.slice(0, 10).split('-');

  return `${day}/${month}/${year}`;
}

// The target must be strictly after today.
export function checkDate(text: string, now: Date = new Date()): DateCheck {
  const iso = parseDisplayDate(text);
  if (!iso) return 'invalid';

  return iso > todayIso(now) ? 'ok' : 'past';
}
