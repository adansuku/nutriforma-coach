// Test-only helpers for pressable primitives (NUTRI-113). Not imported by app
// code. The pressed state of a Pressable cannot be driven from Jest (no
// native responder), so these call the style callback directly.
import { act, fireEvent } from '@testing-library/react-native';
import { Platform, StyleSheet, type ViewStyle } from 'react-native';
import type { ReactTestInstance } from 'react-test-renderer';

type StyleFn = (state: { pressed: boolean }) => unknown;

/** Flattened style of the pressable around `element` in the given state. */
export function pressableStyle(element: ReactTestInstance, pressed: boolean): ViewStyle {
  let node: ReactTestInstance | null = element;
  while (node && typeof node.props.style !== 'function') node = node.parent;
  if (!node) return StyleSheet.flatten(element.props.style) ?? {};
  return StyleSheet.flatten((node.props.style as StyleFn)({ pressed }) as ViewStyle) ?? {};
}

/**
 * Runs `body` with `Platform.OS` set to `os`, restoring it afterwards (also
 * after an async body settles).
 */
export function withPlatform<T>(os: typeof Platform.OS, body: () => T): T {
  const original = Platform.OS;
  const restore = () => Object.defineProperty(Platform, 'OS', { value: original, configurable: true });
  Object.defineProperty(Platform, 'OS', { value: os, configurable: true });
  let result: T;
  try {
    result = body();
  } catch (error) {
    restore();
    throw error;
  }
  if (result instanceof Promise) return result.finally(restore) as T;
  restore();
  return result;
}

/** Gives `element` keyboard focus as the browser reports it (`:focus-visible`). */
export function keyboardFocus(element: ReactTestInstance) {
  act(() => {
    fireEvent(element, 'focus', { nativeEvent: { target: { matches: () => true } } });
  });
}

/** Minimum height of a control, from its own style or its hit slop. */
export function touchHeight(element: ReactTestInstance): number {
  const style = pressableStyle(element, false);
  const slop = element.props.hitSlop;
  const extra = typeof slop === 'number' ? slop * 2 : slop ? (slop.top ?? 0) + (slop.bottom ?? 0) : 0;
  const height = Number(style.minHeight ?? style.height ?? 0);
  return height + extra;
}
