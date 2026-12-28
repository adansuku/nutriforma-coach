import { Ionicons } from '@expo/vector-icons';
import { StyleSheet, Text, View } from 'react-native';
import { Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { Button } from './button';

type Props = {
  title: string;
  message?: string;
  /** Ionicons outline name; defaults to a neutral leaf. */
  icon?: keyof typeof Ionicons.glyphMap;
  /** Optional single action ("Crear objetivo"); both or neither. */
  actionLabel?: string;
  onAction?: () => void;
};

// "Nothing here yet" (NUTRI-112): never used for a failed load — that is
// ErrorState. The action is primary because it is the only thing to do.
export function EmptyState({ title, message, icon = 'leaf-outline', actionLabel, onAction }: Props) {
  const c = useColors();

  return (
    <View style={styles.wrap}>
      <View style={[styles.icon, { backgroundColor: c.greenSoft }]}>
        <Ionicons name={icon} size={32} color={c.greenText} />
      </View>
      <View accessible accessibilityLabel={message ? `${title}. ${message}` : title} style={styles.copy}>
        <Text style={[styles.title, { color: c.ink }]}>{title}</Text>
        {message ? <Text style={[styles.body, { color: c.inkMuted }]}>{message}</Text> : null}
      </View>
      {actionLabel && onAction ? <Button label={actionLabel} onPress={onAction} /> : null}
    </View>
  );
}

const styles = StyleSheet.create({
  wrap: { alignItems: 'center', gap: Spacing.three, paddingVertical: Spacing.five, paddingHorizontal: Spacing.screen },
  icon: { width: 64, height: 64, borderRadius: 32, alignItems: 'center', justifyContent: 'center' },
  copy: { alignItems: 'center', gap: Spacing.two, maxWidth: 420 },
  title: { ...Type.subtitle, textAlign: 'center' },
  body: { ...Type.body, textAlign: 'center' },
});
