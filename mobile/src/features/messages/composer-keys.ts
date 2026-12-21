import { Platform, type NativeSyntheticEvent, type TextInputKeyPressEventData } from 'react-native';

// What react-native-web hands to onKeyPress: the DOM keyboard event, whose
// native event also carries the modifier keys and the IME state.
type WebKeyData = TextInputKeyPressEventData & { shiftKey?: boolean; isComposing?: boolean; keyCode?: number };

/**
 * Keyboard props for the multiline message composer (C34). On web, Enter
 * sends and Shift+Enter keeps inserting a newline, as in any chat; while an
 * IME is composing (accented or Asian input) Enter is left to it. On a phone
 * the return key keeps inserting a newline and the send button sends, so this
 * returns nothing there.
 */
export function composerKeyProps(onSend: () => void) {
  if (Platform.OS !== 'web') return null;
  return {
    onKeyPress: (event: NativeSyntheticEvent<TextInputKeyPressEventData>) => {
      const data = event.nativeEvent as WebKeyData;
      const composing = data.isComposing === true || data.keyCode === 229;
      if (data.key !== 'Enter' || data.shiftKey || composing) return;
      event.preventDefault();
      onSend();
    },
  };
}
