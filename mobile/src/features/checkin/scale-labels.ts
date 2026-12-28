// PROVISIONAL: the meaning of the 1-5 scales (what "energy 2" is) still has to
// be validated by the domain expert (docs/05-reglas/motor-reglas.md §5.5). These
// labels are a reasonable starting point so the UI never shows bare numbers.
// Each set answers its own question; the values sent to the API are the numbers.
import type { Option } from '@/constants/profile-options';
import { t, type Key } from '@/i18n';

// Options whose values are consecutive numbers starting at `first`.
function options(first: number, keys: Key[]): Option[] {
  return keys.map((key, i) => ({ value: String(first + i), label: t(key) }));
}

export const ENERGY_OPTIONS = options(1, [
  'checkin.energy.veryLow',
  'checkin.energy.low',
  'checkin.energy.normal',
  'checkin.energy.high',
  'checkin.energy.veryHigh',
]);
export const HUNGER_OPTIONS = options(1, [
  'checkin.hunger.none',
  'checkin.hunger.little',
  'checkin.hunger.normal',
  'checkin.hunger.quite',
  'checkin.hunger.much',
]);
export const SLEEP_OPTIONS = options(1, [
  'checkin.sleep.veryBad',
  'checkin.sleep.bad',
  'checkin.sleep.normal',
  'checkin.sleep.good',
  'checkin.sleep.veryGood',
]);
export const ADHERENCE_OPTIONS = options(1, [
  'checkin.adherence.none',
  'checkin.adherence.little',
  'checkin.adherence.half',
  'checkin.adherence.almost',
  'checkin.adherence.full',
]);

// digest_bloating: 0-3 per docs/06-microbiota/enfoque-microbiota.md.
export const DIGEST_BLOATING_OPTIONS = options(0, [
  'checkin.bloating.none',
  'checkin.bloating.mild',
  'checkin.bloating.moderate',
  'checkin.bloating.intense',
]);

// digest_transit: 1-7, Bristol stool scale (simplified labels for the UI).
export const DIGEST_TRANSIT_OPTIONS = options(1, [
  'checkin.transit.veryHard',
  'checkin.transit.hard',
  'checkin.transit.somewhatHard',
  'checkin.transit.normal',
  'checkin.transit.somewhatSoft',
  'checkin.transit.soft',
  'checkin.transit.liquid',
]);

// Values outside this range trigger the clinical disclaimer in the check-in
// result (see docs/06-microbiota/enfoque-microbiota.md — clinical red lines).
export const DIGEST_TRANSIT_NORMAL_RANGE: readonly [number, number] = [3, 5];
