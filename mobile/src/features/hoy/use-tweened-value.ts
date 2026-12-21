import { useEffect, useRef, useState } from 'react';
import type { MotionToken } from '@/constants/theme';
import { useMotion } from '@/hooks/use-motion';

/**
 * A number that glides to each new `target` over a motion token (ease-out),
 * for the fill of the kcal ring when a meal turns done (NUTRI-113, T3). The
 * first value is shown as is (no animation on the first load), and under
 * Reduce Motion the target is returned at once.
 *
 * It runs on the JS thread with `requestAnimationFrame`: the ring is an SVG
 * whose dash offset is a plain prop, and the tween is one short (≤ 250 ms)
 * change, so no animated-props plumbing is needed.
 */
export function useTweenedValue(target: number, token: MotionToken = 'base'): number {
  const motion = useMotion();
  const { duration, easing } = motion.timing(token);
  const [shown, setShown] = useState(target);
  const current = useRef(target);

  useEffect(() => {
    const from = current.current;
    if (duration === 0 || from === target) {
      current.current = target;
      return;
    }
    const startedAt = Date.now();
    let frame = 0;
    const step = () => {
      const progress = Math.min(1, (Date.now() - startedAt) / duration);
      const value = from + (target - from) * easing(progress);
      current.current = value;
      setShown(value);
      if (progress < 1) frame = requestAnimationFrame(step);
    };
    frame = requestAnimationFrame(step);
    return () => cancelAnimationFrame(frame);
    // `easing` is a new function each render; the curve itself never changes.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [target, duration]);

  return duration === 0 ? target : shown;
}
