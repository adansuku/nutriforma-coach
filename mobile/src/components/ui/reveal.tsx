import type { StyleProp, ViewStyle } from 'react-native';
import Animated from 'react-native-reanimated';
import { useMotion } from '@/hooks/use-motion';

type Props = {
  children: React.ReactNode;
  style?: StyleProp<ViewStyle>;
  /** `fade` (default) or `slideUp` (fade + 8 px rise) for a new step or card. */
  variant?: 'fade' | 'slideUp';
};

// Soft entrance (`Motion.base`, ease-out) for content that appears after an
// action (a preview, a confirmation step, a notice). Skipped entirely under
// Reduce Motion: the content is simply there.
export function Reveal({ children, style, variant = 'fade' }: Props) {
  const motion = useMotion();

  return (
    <Animated.View entering={motion.entering[variant]} style={style}>
      {children}
    </Animated.View>
  );
}
