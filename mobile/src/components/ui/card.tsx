import { Pressable, StyleSheet, Text, View, type ViewStyle } from 'react-native';
import { Radius, Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';

type Props = {
  children: React.ReactNode;
  title?: string;
  onPress?: () => void;
  style?: ViewStyle;
};

// Surface block used for every grouped piece of content: no border, no shadow.
export function Card({ children, title, onPress, style }: Props) {
  const c = useColors();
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
        accessibilityLabel={title}
        style={({ pressed }) => [...cardStyle, pressed && styles.dimmed]}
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
  dimmed: { opacity: 0.85 },
});
