// delta_kcal from the API is already a percentage (e.g. -8 means -8%).
export function formatKcalPercent(deltaKcal: number): string {
  const sign = deltaKcal > 0 ? '+' : '';
  return `${sign}${deltaKcal}%`;
}

// delta_volume from the API is a fraction (e.g. -0.25 means -25%).
export function formatVolumePercent(deltaVolume: number): string {
  const pct = Math.round(deltaVolume * 100);
  const sign = pct > 0 ? '+' : '';
  return `${sign}${pct}%`;
}

// Weight in kg with one decimal at most and a Spanish comma (78,4).
export function formatWeight(kg: number): string {
  return (Math.round(kg * 10) / 10).toFixed(1).replace('.', ',').replace(',0', '');
}
