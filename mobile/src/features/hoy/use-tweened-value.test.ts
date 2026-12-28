import { act, renderHook } from '@testing-library/react-native';
import * as Reanimated from 'react-native-reanimated';
import { Motion } from '@/constants/theme';
import { useTweenedValue } from './use-tweened-value';

describe('useTweenedValue', () => {
  let now = 0;
  let frames: FrameRequestCallback[] = [];
  const runFrame = (at: number) => {
    now = at;
    const pending = frames;
    frames = [];
    act(() => pending.forEach((callback) => callback(at)));
  };

  beforeEach(() => {
    now = 1_000;
    frames = [];
    jest.spyOn(Date, 'now').mockImplementation(() => now);
    jest.spyOn(globalThis, 'requestAnimationFrame').mockImplementation((callback: FrameRequestCallback) => {
      frames.push(callback);
      return frames.length;
    });
    jest.spyOn(globalThis, 'cancelAnimationFrame').mockImplementation(() => {});
  });

  afterEach(() => jest.restoreAllMocks());

  it('shows the first value at once and glides to the next one', () => {
    const { result, rerender } = renderHook(({ target }: { target: number }) => useTweenedValue(target), {
      initialProps: { target: 0.2 },
    });
    expect(result.current).toBe(0.2);
    expect(frames).toHaveLength(0);

    rerender({ target: 0.6 });
    runFrame(1_000 + Motion.base / 2);
    expect(result.current).toBeGreaterThan(0.2);
    expect(result.current).toBeLessThan(0.6);

    runFrame(1_000 + Motion.base);
    expect(result.current).toBeCloseTo(0.6);
    expect(frames).toHaveLength(0);
  });

  it('jumps to the target under Reduce Motion', () => {
    jest.spyOn(Reanimated, 'useReducedMotion').mockReturnValue(true);
    const { result, rerender } = renderHook(({ target }: { target: number }) => useTweenedValue(target), {
      initialProps: { target: 0.2 },
    });

    rerender({ target: 0.9 });
    expect(result.current).toBe(0.9);
    expect(frames).toHaveLength(0);
  });
});
