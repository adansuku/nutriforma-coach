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
