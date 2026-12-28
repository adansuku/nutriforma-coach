import { renderHook } from '@testing-library/react-native';
import { Platform } from 'react-native';
import * as Reanimated from 'react-native-reanimated';
import { Motion } from '@/constants/theme';
import { POP_FROM_SCALE, SLIDE_UP_DISTANCE, useMotion } from './use-motion';

type KeyframeMock = { definitions: Record<number, { transform: object[] }>; durationMs: number };

describe('useMotion', () => {
  afterEach(() => jest.restoreAllMocks());

  it('returns the token durations and ease-out presets when motion is allowed', () => {
    const { result } = renderHook(() => useMotion());

    expect(result.current.reduceMotion).toBe(false);
    expect(result.current.duration('fast')).toBe(Motion.fast);
    expect(result.current.duration('base')).toBe(Motion.base);
    expect(result.current.duration('slow')).toBe(Motion.slow);
    expect(result.current.timing('base')).toMatchObject({ duration: Motion.base });
    expect(typeof result.current.timing('base').easing).toBe('function');
    expect(result.current.entering.fade).toBeDefined();
    expect(result.current.entering.sheet).toBeDefined();
    expect(result.current.exiting.fade).toBeDefined();

    const slideUp = result.current.entering.slideUp as unknown as KeyframeMock;
    expect(slideUp.durationMs).toBe(Motion.base);
    expect(slideUp.definitions[0].transform).toEqual([{ translateY: SLIDE_UP_DISTANCE }]);
    const pop = result.current.entering.pop as unknown as KeyframeMock;
    expect(pop.durationMs).toBe(Motion.slow);
    expect(pop.definitions[0].transform).toEqual([{ scale: POP_FROM_SCALE }]);
  });

  // On the web a custom Keyframe entrance leaves the element at
  // `position: absolute` and the next one overlaps it (the «Siguiente» button
  // over the check-in question).
  it('uses built-in entrances instead of custom keyframes on the web', () => {
    jest.replaceProperty(Platform, 'OS', 'web');
    const { result } = renderHook(() => useMotion());

    const { slideUp, pop } = result.current.entering;
    expect(slideUp).toBeDefined();
    expect(slideUp).not.toBeInstanceOf(Reanimated.Keyframe);
    expect(pop).toBeDefined();
    expect(pop).not.toBeInstanceOf(Reanimated.Keyframe);
  });

  it('moves nothing under Reduce Motion', () => {
    jest.spyOn(Reanimated, 'useReducedMotion').mockReturnValue(true);
    const { result } = renderHook(() => useMotion());

    expect(result.current.reduceMotion).toBe(true);
    (['fast', 'base', 'slow'] as const).forEach((token) => {
      expect(result.current.duration(token)).toBe(0);
      expect(result.current.timing(token).duration).toBe(0);
    });
    expect(result.current.entering).toEqual({ fade: undefined, slideUp: undefined, pop: undefined, sheet: undefined });
    expect(result.current.exiting).toEqual({ fade: undefined });
  });
});
