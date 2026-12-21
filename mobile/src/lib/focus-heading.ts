import { useEffect, useRef, type RefObject } from 'react';
import { AccessibilityInfo, Platform, type Text } from 'react-native';

type WebHeading = { focus?: (options?: { preventScroll?: boolean }) => void; setAttribute?: (name: string, value: string) => void };

/**
 * Moves the screen reader (native) or the keyboard focus (web) to a heading,
 * e.g. the new question after «Siguiente» (A24). Best effort: it never throws.
 */
export function focusHeading(node: Text | null) {
  if (!node) return;
  try {
    if (Platform.OS === 'web') {
      // React Native Web hands the DOM element; a heading needs tabindex to take focus.
      const element = node as unknown as WebHeading;
      element.setAttribute?.('tabindex', '-1');
      element.focus?.({ preventScroll: true });
      return;
    }
    AccessibilityInfo.sendAccessibilityEvent(node, 'focus');
  } catch {
    // Focus is a nicety: a step must change even if the platform refuses it.
  }
}

/**
 * Ref for a step's heading that takes the focus each time `step` changes,
 * but not on the first render (the screen reader starts at the top already).
 */
export function useStepHeadingFocus(step: number): RefObject<Text | null> {
  const ref = useRef<Text>(null);
  const shown = useRef(step);

  useEffect(() => {
    if (shown.current === step) return;
    shown.current = step;
    focusHeading(ref.current);
  }, [step]);

  return ref;
}
