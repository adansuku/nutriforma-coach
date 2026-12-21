import * as Haptics from 'expo-haptics';
import { Platform } from 'react-native';

// Optional touch feedback (NUTRI-113). Haptics only add to a visible change,
// never replace it, so every call is fire-and-forget: a no-op on web (the
// Vibration API there buzzes the whole phone and is not what we mean), and a
// device without a Taptic Engine or vibrator just stays silent.

function fire(feedback: () => Promise<void>) {
  if (Platform.OS === 'web') return;
  try {
    feedback().catch(() => undefined);
  } catch {
    // The native module may be missing (Expo Go, tests): nothing to do.
  }
}

/** A light tap: something was marked as done. */
export function hapticLight() {
  fire(() => Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Light));
}

/** A success pattern: the whole day is done, a streak grew. */
export function hapticSuccess() {
  fire(() => Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success));
}
