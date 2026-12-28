import { DIGEST_TRANSIT_NORMAL_RANGE } from './scale-labels';

// R10 (backend) fires when digest_bloating >= 2 OR digest_transit is outside
// the Bristol "normal" range (3-5) — see backend/app/domain/rules/checkin_rules/
// rule_r10.rb. The clinical disclaimer must track the same condition, whether
// it's applied to the live form or to a historical checkin.
export function needsClinicalDisclaimer(signals: {
  digestBloating?: number | null;
  digestTransit?: number | null;
  rule?: string | null;
}): boolean {
  const [transitLow, transitHigh] = DIGEST_TRANSIT_NORMAL_RANGE;
  const bloatingHigh = signals.digestBloating != null && signals.digestBloating >= 2;
  const transitOff =
    signals.digestTransit != null && (signals.digestTransit < transitLow || signals.digestTransit > transitHigh);

  return signals.rule === 'R10' || bloatingHigh || transitOff;
}
