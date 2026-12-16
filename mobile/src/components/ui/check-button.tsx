import { Ionicons } from '@expo/vector-icons';
import { Pressable, StyleSheet } from 'react-native';
import Animated, { useAnimatedStyle, useReducedMotion, useSharedValue, withTiming } from 'react-native-reanimated';
import { TouchTarget } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';

type Props = {
  checked: boolean;
  onPress: () => void;
  /** What is being marked ("Sentadilla"); the role and state are announced apart. */
  label: string;
  busy?: boolean;
};

// Big round "done" check (NUTRI-024): 48 px hit target, green fill with a tick
// when checked, track ring when pending. Pressing pops the circle (200 ms,
// ease-out) unless Reduce Motion is on, in which case it just swaps state.
export function CheckButton({ checked, onPress, label, busy = false }: Props) {
  const c = useColors();
  const reduceMotion = useReducedMotion();
  const scale = useSharedValue(1);
  const animatedStyle = useAnimatedStyle(() => ({ transform: [{ scale: scale.get() }] }));

  const press = () => {
    if (busy) return;
    if (!reduceMotion) {
      scale.set(0.82);
      scale.set(withTiming(1, { duration: 200 }));
    }
    onPress();
  };

  return (
    <Pressable
      onPress={press}
      accessibilityRole="checkbox"
      accessibilityLabel={label}
      accessibilityState={{ checked, busy }}
      hitSlop={4}
      style={({ pressed }) => [styles.target, pressed && styles.pressed]}
    >
      <Animated.View
        style={[
          styles.circle,
          checked
            ? { backgroundColor: c.green, borderColor: c.green }
            : { backgroundColor: c.background, borderColor: c.track },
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
  },
  circle: {
    width: 36,
    height: 36,
    borderRadius: 18,
    borderWidth: 2,
    alignItems: 'center',
    justifyContent: 'center',
  },
  pressed: { opacity: 0.8 },
});
