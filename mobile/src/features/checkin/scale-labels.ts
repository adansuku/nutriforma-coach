// PROVISIONAL — la semántica de las escalas 1-5 (qué significa "energía 2")
// está pendiente de validación por el socio experto (docs/05-reglas/
// motor-reglas.md §5.5). Estas etiquetas son un punto de partida razonable
// para no mostrar números pelados en la UI; sustituir cuando llegue la
// validación real, sin tocar el resto de la pantalla.
import type { Option } from '@/constants/profile-options';

function scale(labels: [string, string, string, string, string]): Option[] {
  return labels.map((label, i) => ({ value: String(i + 1), label }));
}

export const ENERGY_OPTIONS = scale(['Muy baja', 'Baja', 'Normal', 'Alta', 'Muy alta']);
export const HUNGER_OPTIONS = scale(['Ninguna', 'Poca', 'Normal', 'Bastante', 'Mucha']);
export const SLEEP_OPTIONS = scale(['Muy malo', 'Malo', 'Normal', 'Bueno', 'Muy bueno']);
export const ADHERENCE_OPTIONS = scale(['Muy baja', 'Baja', 'Media', 'Alta', 'Total']);

// digest_bloating: 0-3 per docs/06-microbiota/enfoque-microbiota.md.
export const DIGEST_BLOATING_OPTIONS: Option[] = [
  { value: '0', label: 'Nada' },
  { value: '1', label: 'Leve' },
  { value: '2', label: 'Moderada' },
  { value: '3', label: 'Intensa' },
];

// digest_transit: 1-7, Bristol stool scale (simplified labels for the UI).
export const DIGEST_TRANSIT_OPTIONS: Option[] = [
  { value: '1', label: '1 — Muy duro' },
  { value: '2', label: '2 — Duro' },
  { value: '3', label: '3 — Algo duro' },
  { value: '4', label: '4 — Normal' },
  { value: '5', label: '5 — Algo blando' },
  { value: '6', label: '6 — Blando' },
  { value: '7', label: '7 — Líquido' },
];

// Values outside this range trigger the clinical disclaimer in the check-in
// result (see docs/06-microbiota/enfoque-microbiota.md — clinical red lines).
export const DIGEST_TRANSIT_NORMAL_RANGE: readonly [number, number] = [3, 5];
