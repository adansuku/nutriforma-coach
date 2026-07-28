// Profile enum options: Spanish label + backend value (from docs/03-api).
// Keeping these here avoids drifting from the API contract.

export type Option = { value: string; label: string };

export const SEX: Option[] = [
  { value: 'male', label: 'Hombre' },
  { value: 'female', label: 'Mujer' },
];

export const GOAL: Option[] = [
  { value: 'lose_fat', label: 'Perder grasa' },
  { value: 'strength', label: 'Fuerza' },
  { value: 'performance', label: 'Rendimiento' },
  { value: 'health', label: 'Salud' },
  { value: 'rehab', label: 'Readaptación' },
];

export const SPORT: Option[] = [
  { value: 'trail', label: 'Trail' },
  { value: 'road', label: 'Asfalto' },
  { value: 'strength', label: 'Fuerza' },
];

export const LEVEL: Option[] = [
  { value: 'beginner', label: 'Principiante' },
  { value: 'intermediate', label: 'Intermedio' },
  { value: 'advanced', label: 'Avanzado' },
];

export const EQUIPMENT: Option[] = [
  { value: 'home', label: 'Casa' },
  { value: 'gym', label: 'Gimnasio' },
];

// Same 10 zones as backend/app/domain/rules/injury_zone_map.rb — only these
// exclude exercises from the generated training plan. `value` matches the
// Ruby map's keys (no accents; matching there is accent-insensitive anyway).
export const INJURY_AREAS: Option[] = [
  { value: 'rodilla', label: 'Rodilla' },
  { value: 'tobillo', label: 'Tobillo' },
  { value: 'cadera', label: 'Cadera' },
  { value: 'isquiotibial', label: 'Isquiotibial' },
  { value: 'hombro', label: 'Hombro' },
  { value: 'muneca', label: 'Muñeca' },
  { value: 'codo', label: 'Codo' },
  { value: 'lumbar', label: 'Lumbar' },
  { value: 'espalda', label: 'Espalda' },
  { value: 'cuello', label: 'Cuello' },
];
