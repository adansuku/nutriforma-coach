import {
  Easing,
  FadeIn,
  FadeOut,
  Keyframe,
  SlideInDown,
  useReducedMotion,
  type ReanimatedKeyframe,
} from 'react-native-reanimated';
import { Motion, type MotionToken } from '@/constants/theme';

/** Distance of the fade + slide-up entrance (sistema-visual.md §Movimiento). */
export const SLIDE_UP_DISTANCE = 8;
/** Starting scale of the "pop" (a check turning done, the streak count). */
export const POP_FROM_SCALE = 0.85;

type EnteringPresets = {
  /** Plain fade-in: a notice, a result, the sheet's veil. */
  fade: FadeIn | undefined;
  /** Fade + 8 px slide up: a new step, a card that appears. */
  slideUp: ReanimatedKeyframe | undefined;
  /** Short scale pop: something turned done, a celebration. */
  pop: ReanimatedKeyframe | undefined;
  /** Bottom sheet panel rising from the edge. */
  sheet: SlideInDown | undefined;
};

type ExitingPresets = {
  fade: FadeOut | undefined;
};

export type MotionHelpers = {
  /** System Reduce Motion: when on, nothing moves (instant changes only). */
  reduceMotion: boolean;
  /** Duration of a token in ms; 0 under Reduce Motion. */
  duration: (token: MotionToken) => number;
  /** `withTiming` config (duration + ease-out) for a token. */
  timing: (token: MotionToken) => { duration: number; easing: (value: number) => number };
  /** Layout animations for `entering`; all `undefined` under Reduce Motion. */
  entering: EnteringPresets;
  /** Layout animations for `exiting`; all `undefined` under Reduce Motion. */
  exiting: ExitingPresets;
};

const NO_ENTERING: EnteringPresets = { fade: undefined, slideUp: undefined, pop: undefined, sheet: undefined };
const NO_EXITING: ExitingPresets = { fade: undefined };

/**
 * The one motion helper of the app (NUTRI-113): every animation reads its
 * duration and preset here, so they all stay within 150–250 ms, ease-out, and
 * none runs when the system asks to reduce motion.
 *
 * Presets and the easing curve are getters, built only when a component
 * reads them: most callers need just `reduceMotion` or `duration`, and screens
 * rendered with a minimal reanimated mock in tests do not need every builder.
 */
export function useMotion(): MotionHelpers {
  const reduceMotion = useReducedMotion();
  const easeOut = () => Easing.out(Easing.cubic);
  const duration = (token: MotionToken) => (reduceMotion ? 0 : Motion[token]);

  return {
    reduceMotion,
    duration,
    timing: (token) => ({ duration: duration(token), easing: easeOut() }),
    entering: reduceMotion
      ? NO_ENTERING
      : {
          get fade() {
            return FadeIn.duration(Motion.base).easing(easeOut());
          },
          get slideUp() {
            return new Keyframe({
              0: { opacity: 0, transform: [{ translateY: SLIDE_UP_DISTANCE }] },
              100: { opacity: 1, transform: [{ translateY: 0 }], easing: easeOut() },
            }).duration(Motion.base);
          },
          get pop() {
            return new Keyframe({
              0: { opacity: 0, transform: [{ scale: POP_FROM_SCALE }] },
              100: { opacity: 1, transform: [{ scale: 1 }], easing: easeOut() },
            }).duration(Motion.slow);
          },
          get sheet() {
            return SlideInDown.duration(Motion.base).easing(easeOut());
          },
        },
    exiting: reduceMotion
      ? NO_EXITING
      : {
          get fade() {
            return FadeOut.duration(Motion.fast).easing(easeOut());
          },
        },
  };
}
