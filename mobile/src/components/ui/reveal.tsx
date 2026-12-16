import type { StyleProp, ViewStyle } from 'react-native';
import Animated, { FadeIn, useReducedMotion } from 'react-native-reanimated';

type Props = {
  children: React.ReactNode;
  style?: StyleProp<ViewStyle>;
};

// Soft fade-in for content that appears after an action (a preview, a
// confirmation step, a notice). Skipped entirely under reduced motion.
export function Reveal({ children, style }: Props) {
  const reduceMotion = useReducedMotion();

  return (
    <Animated.View entering={reduceMotion ? undefined : FadeIn.duration(220)} style={style}>
      {children}
    </Animated.View>
  );
}
