import { Ionicons } from '@expo/vector-icons';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import { Pressed, Radius, Spacing, TouchTarget, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { t } from '@/i18n';
import { useFocusRing } from './focus-ring';

type Props = {
  icon: keyof typeof Ionicons.glyphMap;
  /** Visible text when `showLabel`, and the accessible name by default. */
  label: string;
  onPress: () => void;
  /** Show `label` under the icon (the design asks icons to carry text). */
  showLabel?: boolean;
  /** Unread count; the badge shows from 1, capped at 99+. */
  count?: number;
  /** Spoken name with the exact count ("Avisos, 3 sin leer"); defaults to `label`. */
  accessibilityLabel?: string;
  accessibilityHint?: string;
  badgeTestID?: string;
};

// 48 px round icon button on surface with an optional counter badge (14 px
// number in a 24 px circle with a 2 px background ring, 20 px inside) and visible label. Shared by the Hoy header buttons.
export function IconButton({
  icon,
  label,
  onPress,
  showLabel,
  count = 0,
  accessibilityLabel,
  accessibilityHint,
  badgeTestID = 'icon-button-badge',
}: Props) {
  const c = useColors();
  const focus = useFocusRing();

  return (
    <Pressable
      onPress={onPress}
      accessibilityRole="button"
      accessibilityLabel={accessibilityLabel ?? label}
      accessibilityHint={accessibilityHint}
      hitSlop={4}
      onFocus={focus.onFocus}
      onBlur={focus.onBlur}
      style={({ pressed }) => [styles.wrap, pressed && styles.pressed, focus.ring]}
    >
      <View style={[styles.circle, { backgroundColor: c.surface }]}>
        <Ionicons name={icon} size={26} color={c.ink} />
        {count > 0 ? (
          <View
            style={[styles.badge, { backgroundColor: c.green, borderColor: c.background }]}
            testID={badgeTestID}
          >
            <Text style={[styles.badgeText, { color: c.onGreen }]}>{count > 99 ? t('ui.badgeOverflow') : count}</Text>
          </View>
        ) : null}
      </View>
      {showLabel ? <Text style={[styles.label, { color: c.ink }]}>{label}</Text> : null}
    </Pressable>
  );
}

const styles = StyleSheet.create({
  wrap: { alignItems: 'center', gap: Spacing.one, minWidth: TouchTarget, minHeight: TouchTarget, borderRadius: Radius.md },
  circle: {
    width: TouchTarget,
    height: TouchTarget,
    borderRadius: Radius.pill,
    alignItems: 'center',
    justifyContent: 'center',
  },
  badge: {
    position: 'absolute',
    top: -Spacing.one,
    right: -Spacing.one,
    minWidth: 24,
    height: 24,
    paddingHorizontal: Spacing.one,
    borderRadius: Radius.pill,
    borderWidth: 2,
    alignItems: 'center',
    justifyContent: 'center',
  },
  badgeText: Type.badge,
  label: Type.secondaryStrong,
  pressed: Pressed,
});
