import type { PlannedExercise, PrescriptionItem } from '@/api/plans';
import { t, type Key } from '@/i18n';

/**
 * What the athlete has to do with one exercise of a session: the columns the
 * app paints itself (sets, reps, rest) plus the backend prescription items
 * (`PrescriptionSerializer`, keys from `Sport::METRICS`).
 */
export type Dose = Pick<PlannedExercise, 'sets' | 'reps' | 'rest_seconds'> & {
  prescription?: PrescriptionItem[];
};

/** One piece of the prescription, ready for a line («Deja 2 en reserva») or a tile («Repeticiones en reserva» · «2»). */
export type DosePart = { key: string; label: string; value: string; text: string };

export type DoseSummary = {
  /** The big line: volume and load («4 × 5-6 · 60 kg», «2 × 5 min», «105 min»). */
  main: string | null;
  /** Everything else in plain language, in the backend order, rest first. */
  details: DosePart[];
};

// Inline text of each known key, value with its unit (B23).
const TEXT: Record<string, Key> = {
  sets: 'prescription.sets',
  reps: 'prescription.reps',
  rounds: 'prescription.rounds',
  weight_kg: 'prescription.weight_kg',
  rir: 'prescription.rir',
  rpe: 'prescription.rpe',
  work_seconds: 'prescription.work_seconds',
  rest_seconds: 'prescription.rest_seconds',
  duration_minutes: 'prescription.duration_minutes',
  distance_m: 'prescription.distance_m',
  elevation_gain_m: 'prescription.elevation_gain_m',
  pace: 'prescription.pace',
  heart_rate_zone: 'prescription.heart_rate_zone',
  power_watts: 'prescription.power_watts',
  intensity: 'prescription.intensity',
};

// Singular of the countable keys («1 serie», «1 ronda»).
const TEXT_ONE: Record<string, Key> = {
  sets: 'prescription.setsOne',
  reps: 'prescription.repsOne',
  rounds: 'prescription.roundsOne',
};

// Tile label and tile value (unit only) of each known key.
const LABEL: Record<string, Key> = {
  sets: 'prescription.label.sets',
  reps: 'prescription.label.reps',
  rounds: 'prescription.label.rounds',
  weight_kg: 'prescription.label.weight_kg',
  rir: 'prescription.label.rir',
  rpe: 'prescription.label.rpe',
  work_seconds: 'prescription.label.work_seconds',
  rest_seconds: 'prescription.label.rest_seconds',
  duration_minutes: 'prescription.label.duration_minutes',
  distance_m: 'prescription.label.distance_m',
  elevation_gain_m: 'prescription.label.elevation_gain_m',
  pace: 'prescription.label.pace',
  heart_rate_zone: 'prescription.label.heart_rate_zone',
  power_watts: 'prescription.label.power_watts',
  intensity: 'prescription.label.intensity',
};

const UNIT: Partial<Record<string, Key>> = {
  weight_kg: 'prescription.unit.kg',
  rpe: 'prescription.unit.outOfTen',
  work_seconds: 'prescription.unit.seconds',
  rest_seconds: 'prescription.unit.seconds',
  duration_minutes: 'prescription.unit.minutes',
  distance_m: 'prescription.unit.meters',
  elevation_gain_m: 'prescription.unit.meters',
  power_watts: 'prescription.unit.watts',
};

// What one set or round lasts, in the order the main line prefers them.
const AMOUNT_KEYS = ['duration_minutes', 'work_seconds', 'distance_m'];

/** "1.5" → "1,5": the backend formats numbers with a dot. */
export function localNumber(value: string): string {
  return /^-?\d+\.\d+$/.test(value.trim()) ? value.trim().replace('.', ',') : value.trim();
}

function text(key: string, value: string): string {
  const one = TEXT_ONE[key];
  if (one && value === '1') return t(one);
  return t(TEXT[key], { value });
}

function part(key: string, rawValue: string, fallbackLabel = ''): DosePart {
  const value = localNumber(rawValue);
  if (!TEXT[key]) {
    // A key the app does not know yet: the backend label as it comes.
    return { key, label: fallbackLabel, value, text: t('prescription.fallback', { label: fallbackLabel, value }) };
  }
  const unit = UNIT[key];

  return { key, label: t(LABEL[key]), value: unit ? t(unit, { value }) : value, text: text(key, value) };
}

/** Plain-language summary of an exercise's prescription (B23, B49–B51). */
export function describeDose(dose: Dose): DoseSummary {
  const items = (dose.prescription ?? []).filter((item) => item.value?.trim());
  const byKey = new Map(items.map((item) => [item.key, item]));
  const used = new Set<string>();
  const value = (key: string) => {
    const item = byKey.get(key);
    return item ? localNumber(item.value) : null;
  };

  // `sets` arrives as a column and, without reps, also as an item: one of them.
  const sets = dose.sets !== null && dose.sets !== undefined ? String(dose.sets) : value('sets');
  used.add('sets');
  const reps = dose.reps?.trim() || null;
  const rounds = value('rounds');
  const amountKey = AMOUNT_KEYS.find((key) => byKey.has(key)) ?? null;
  const amount = amountKey ? text(amountKey, value(amountKey)!) : null;

  let volume: string | null = null;
  if (sets && reps) {
    volume = t('prescription.setsReps', { sets, reps });
  } else if (reps) {
    volume = text('reps', reps);
  } else if (amount && rounds) {
    volume = t('prescription.roundsOf', { rounds: text('rounds', rounds), amount });
    used.add('rounds').add(amountKey!);
  } else if (amount && sets) {
    volume = t('prescription.setsOf', { sets, amount });
    used.add(amountKey!);
  } else if (amount) {
    volume = amount;
    used.add(amountKey!);
  } else if (rounds) {
    volume = text('rounds', rounds);
    used.add('rounds');
  } else if (sets) {
    volume = text('sets', sets);
  }

  const weight = value('weight_kg');
  used.add('weight_kg');
  const main = [volume, weight ? text('weight_kg', weight) : null].filter(Boolean).join(' · ') || null;

  const details: DosePart[] = [];
  if (dose.rest_seconds !== null && dose.rest_seconds !== undefined) {
    details.push(part('rest_seconds', String(dose.rest_seconds)));
  }
  for (const item of items) {
    if (used.has(item.key) || item.key === 'rest_seconds' || item.key === 'reps') continue;
    details.push(part(item.key, item.value, item.label));
  }

  return { main, details };
}

/** How many times the prescription repeats: sets, else rounds, else once. */
function repeats(dose: Dose): number {
  const items = dose.prescription ?? [];
  const raw = dose.sets ?? items.find((item) => item.key === 'sets')?.value ?? items.find((item) => item.key === 'rounds')?.value;
  const count = Number(raw);

  return Number.isFinite(count) && count > 0 ? count : 1;
}

function numberOf(dose: Dose, key: string): number | null {
  const raw = dose.prescription?.find((item) => item.key === key)?.value;
  if (raw === undefined) return null;
  const count = Number(raw);

  return Number.isFinite(count) ? count : null;
}

/**
 * Session figures derived from its exercises (B50, B51), for when the session
 * itself does not carry them: total minutes (only when every exercise has a
 * duration, so the sum is never short) and total elevation.
 */
export function sessionTotals(exercises: Dose[]): { minutes: number | null; elevation: number | null } {
  let minutes: number | null = exercises.length ? 0 : null;
  let elevation: number | null = null;

  for (const exercise of exercises) {
    const times = repeats(exercise);
    const duration = numberOf(exercise, 'duration_minutes');
    const work = numberOf(exercise, 'work_seconds');
    const each = duration ?? (work !== null ? work / 60 : null);
    minutes = minutes !== null && each !== null ? minutes + each * times : null;

    const climb = numberOf(exercise, 'elevation_gain_m');
    if (climb !== null) elevation = (elevation ?? 0) + climb * times;
  }

  return { minutes: minutes ? Math.round(minutes) : null, elevation: elevation ? Math.round(elevation) : null };
}

/** Gym-like sessions count «ejercicios»; the rest (a run, a match) count «partes» (B52). */
export function countsExercises(exercises: Pick<Dose, 'reps'>[]): boolean {
  return exercises.some((exercise) => Boolean(exercise.reps?.trim()));
}

/** The prescription travels to the exercise detail as one route param (B33). */
export function encodeDose(dose: Dose): string {
  return JSON.stringify({
    sets: dose.sets ?? null,
    reps: dose.reps ?? null,
    rest_seconds: dose.rest_seconds ?? null,
    prescription: dose.prescription ?? [],
  });
}

const isText = (value: unknown): value is string => typeof value === 'string';
const isCount = (value: unknown): value is number | null => value === null || typeof value === 'number';

/** Back from the route param; anything malformed (a hand-edited URL) is null. */
export function decodeDose(raw: string | undefined): Dose | null {
  if (!raw) return null;
  try {
    const data: unknown = JSON.parse(raw);
    if (typeof data !== 'object' || data === null) return null;
    const { sets, reps, rest_seconds: rest, prescription } = data as Record<string, unknown>;
    if (!isCount(sets) || !isCount(rest) || !(reps === null || isText(reps))) return null;
    const items = Array.isArray(prescription)
      ? prescription.filter(
          (item): item is PrescriptionItem =>
            typeof item === 'object' && item !== null && isText(item.key) && isText(item.label) && isText(item.value),
        )
      : [];

    return { sets, reps, rest_seconds: rest, prescription: items };
  } catch {
    return null;
  }
}
