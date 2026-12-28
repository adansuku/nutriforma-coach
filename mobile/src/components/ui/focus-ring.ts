import { useState } from 'react';
import { Platform, type ViewStyle } from 'react-native';
import { FocusRing } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';

type FocusLikeEvent = { nativeEvent?: unknown };

/**
 * True when the focused element should show a ring. On web this is the
 * browser's `:focus-visible` (keyboard focus, not a mouse click); when the
 * browser cannot tell, a ring is the safe answer.
 */
export function isFocusVisible(event: FocusLikeEvent | undefined): boolean {
  const target = (event?.nativeEvent as { target?: { matches?: (selector: string) => boolean } } | undefined)?.target;
  if (typeof target?.matches !== 'function') return true;
  try {
    return target.matches(':focus-visible');
  } catch {
    return true;
  }
}

/**
 * Visible keyboard focus for pressables on web (NUTRI-113, T7): spread
 * `onFocus`/`onBlur` on the Pressable and add `ring` last to its style. A 2 px
 * `ink` outline drawn outside the control, never the browser's default blue.
 * Phones draw their own focus (switch access, hardware keyboards), so on
 * native the ring is always `null`. `inset` draws it inside the control, for
 * rows in a clipped group (`overflow: hidden`) where an outer ring is cut.
 */
export function useFocusRing({ inset = false }: { inset?: boolean } = {}) {
  const c = useColors();
  const [visible, setVisible] = useState(false);
  const web = Platform.OS === 'web';

  const ring: ViewStyle | null =
    web && visible
      ? { outlineStyle: 'solid', outlineWidth: FocusRing.width, outlineOffset: inset ? -FocusRing.width : FocusRing.offset, outlineColor: c.ink }
      : null;

  return {
    onFocus: (event: FocusLikeEvent) => {
      if (web) setVisible(isFocusVisible(event));
    },
    onBlur: () => {
      if (web) setVisible(false);
    },
    ring,
  };
}
