import { AccessibilityInfo, Platform, type Text } from 'react-native';
import { renderHook } from '@testing-library/react-native';
import { focusHeading, useStepHeadingFocus } from './focus-heading';

describe('focusHeading (A24)', () => {
  beforeEach(() => jest.clearAllMocks());
  afterEach(() => jest.restoreAllMocks());

  it('asks the screen reader to focus the heading on native', () => {
    const send = jest.spyOn(AccessibilityInfo, 'sendAccessibilityEvent').mockImplementation(() => {});
    const node = {} as Text;
    focusHeading(node);
    expect(send).toHaveBeenCalledWith(node, 'focus');
  });

  it('focuses the DOM heading on web, made focusable', () => {
    const original = Platform.OS;
    Object.defineProperty(Platform, 'OS', { value: 'web', configurable: true });
    const element = { setAttribute: jest.fn(), focus: jest.fn() };
    try {
      focusHeading(element as unknown as Text);
    } finally {
      Object.defineProperty(Platform, 'OS', { value: original, configurable: true });
    }
    expect(element.setAttribute).toHaveBeenCalledWith('tabindex', '-1');
    expect(element.focus).toHaveBeenCalled();
  });

  it('never throws and ignores a missing node', () => {
    jest.spyOn(AccessibilityInfo, 'sendAccessibilityEvent').mockImplementation(() => {
      throw new Error('no view');
    });
    expect(() => focusHeading({} as Text)).not.toThrow();
    expect(() => focusHeading(null)).not.toThrow();
  });

  it('focuses on a step change, not on the first render', () => {
    const send = jest.spyOn(AccessibilityInfo, 'sendAccessibilityEvent').mockImplementation(() => {});
    const { result, rerender } = renderHook(({ step }: { step: number }) => useStepHeadingFocus(step), {
      initialProps: { step: 0 },
    });
    (result.current as { current: Text | null }).current = {} as Text;
    rerender({ step: 0 });
    expect(send).not.toHaveBeenCalled();
    rerender({ step: 1 });
    expect(send).toHaveBeenCalledTimes(1);
  });
});
