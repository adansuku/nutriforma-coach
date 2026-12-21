import { Pressable, StyleSheet, Text, View, type ViewStyle } from 'react-native';
import { Pressed, Radius, Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { useFocusRing } from './focus-ring';

type Props = {
  children: React.ReactNode;
  title?: string;
  onPress?: () => void;
  /**
   * Spoken name of a pressable card. A pressable is read as one element, so
   * its content (a ring's «934 de 2 233 kcal») is only heard if it is here
   * (B6). Defaults to `title`.
   */
  accessibilityLabel?: string;
  accessibilityHint?: string;
  style?: ViewStyle;
};

// Surface block used for every grouped piece of content: no border, no shadow.
export function Card({ children, title, onPress, accessibilityLabel, accessibilityHint, style }: Props) {
  const c = useColors();
  const focus = useFocusRing();
  const content = (
    <>
      {title ? <Text style={[styles.title, { color: c.ink }]}>{title}</Text> : null}
      {children}
    </>
  );
  const cardStyle = [styles.card, { backgroundColor: c.surface }, style];

  if (onPress) {
    return (
      <Pressable
        onPress={onPress}
        accessibilityRole="button"
        accessibilityLabel={accessibilityLabel ?? title}
        accessibilityHint={accessibilityHint}
        onFocus={focus.onFocus}
        onBlur={focus.onBlur}
        style={({ pressed }) => [...cardStyle, pressed && styles.pressed, focus.ring]}
      >
        {content}
      </Pressable>
    );
  }

  return <View style={cardStyle}>{content}</View>;
}

const styles = StyleSheet.create({
  card: { borderRadius: Radius.lg, padding: Spacing.three, gap: Spacing.two },
  title: Type.subtitle,
  pressed: Pressed,
});
