import { Ionicons } from '@expo/vector-icons';
import { Pressable, StyleSheet } from 'react-native';
import Animated, { useAnimatedStyle, useSharedValue, withTiming } from 'react-native-reanimated';
import { Pressed, TouchTarget } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { useMotion } from '@/hooks/use-motion';
import { hapticLight } from '@/lib/haptics';
import { useFocusRing } from './focus-ring';

type Props = {
  checked: boolean;
  onPress: () => void;
  /** What is being marked ("Sentadilla"); the role and state are announced apart. */
  label: string;
  busy?: boolean;
};

// Big round "done" check (NUTRI-024): 48 px hit target, green fill with a tick
// when checked, a `control` ring when pending (3:1 on white and surface, B25).
// Pressing pops the circle (`Motion.base`, ease-out) unless Reduce Motion is
// on, in which case it just swaps state. Marking done (not undoing) also gives
// a light haptic tap where the device has one.
export function CheckButton({ checked, onPress, label, busy = false }: Props) {
  const c = useColors();
  const motion = useMotion();
  const focus = useFocusRing();
  const scale = useSharedValue(1);
  const animatedStyle = useAnimatedStyle(() => ({ transform: [{ scale: scale.get() }] }));

  const press = () => {
    if (busy) return;
    if (!motion.reduceMotion) {
      scale.set(0.82);
      scale.set(withTiming(1, motion.timing('base')));
    }
    if (!checked) hapticLight();
    onPress();
  };

  return (
    <Pressable
      onPress={press}
      accessibilityRole="checkbox"
      accessibilityLabel={label}
      accessibilityState={{ checked, busy }}
      hitSlop={4}
      onFocus={focus.onFocus}
      onBlur={focus.onBlur}
      style={({ pressed }) => [styles.target, pressed && styles.pressed, focus.ring]}
    >
      <Animated.View
        testID="check-circle"
        style={[
          styles.circle,
          checked
            ? { backgroundColor: c.green, borderColor: c.green }
            : { backgroundColor: c.background, borderColor: c.control },
          animatedStyle,
        ]}
      >
        {checked ? <Ionicons name="checkmark" size={22} color={c.onGreen} /> : null}
      </Animated.View>
    </Pressable>
  );
}

const styles = StyleSheet.create({
  target: {
    width: TouchTarget,
    height: TouchTarget,
    alignItems: 'center',
    justifyContent: 'center',
    borderRadius: TouchTarget / 2,
  },
  circle: {
    width: 36,
    height: 36,
    borderRadius: 18,
    borderWidth: 2,
    alignItems: 'center',
    justifyContent: 'center',
  },
  pressed: Pressed,
});
