import { Ionicons } from '@expo/vector-icons';
import { Children, Fragment } from 'react';
import { Pressable, StyleSheet, Text, View, type AccessibilityRole, type AccessibilityState } from 'react-native';
import { Radius, Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { t } from '@/i18n';

type SectionProps = {
  /** Group title, announced as a header. */
  title?: string;
  children: React.ReactNode;
};

/** A titled group of SettingRow on one surface block, rows split by hairlines. */
export function SettingsSection({ title, children }: SectionProps) {
  const c = useColors();
  const rows = Children.toArray(children).filter(Boolean);

  return (
    <View style={styles.section}>
      {title ? (
        <Text accessibilityRole="header" style={[styles.title, { color: c.inkMuted }]}>
          {title}
        </Text>
      ) : null}
      <View style={[styles.group, { backgroundColor: c.surface }]}>
        {rows.map((row, index) => (
          <Fragment key={index}>
            {index > 0 ? <View style={[styles.separator, { backgroundColor: c.border }]} /> : null}
            {row}
          </Fragment>
        ))}
      </View>
    </View>
  );
}

type RowProps = {
  label: string;
  /** Current value or a short explanation, under the label. */
  detail?: string;
  icon?: keyof typeof Ionicons.glyphMap;
  /** Whole-row action. Without it the row is static (e.g. a read-only value). */
  onPress?: () => void;
  /**
   * Replaces the chevron (a Switch, a Tag). For a switch row pass `onPress`
   * (the whole row toggles), `accessibilityRole="switch"` and
   * `accessibilityState={{ checked }}`.
   */
  trailing?: React.ReactNode;
  /** Destructive entry (delete account, sign out): AA danger text on surface. */
  variant?: 'default' | 'danger';
  /** Leaves the app (web page, mail): open-in icon, link role and a hint. */
  external?: boolean;
  accessibilityRole?: AccessibilityRole;
  accessibilityState?: AccessibilityState;
  accessibilityHint?: string;
};

/** One 56 px setting: icon, label, detail and chevron / external icon / trailing. */
export function SettingRow({
  label,
  detail,
  icon,
  onPress,
  trailing,
  variant = 'default',
  external,
  accessibilityRole,
  accessibilityState,
  accessibilityHint,
}: RowProps) {
  const c = useColors();
  const tone = variant === 'danger' ? c.dangerText : c.ink;
  const end =
    trailing ??
    (onPress ? (
      <Ionicons name={external ? 'open-outline' : 'chevron-forward'} size={20} color={c.inkMuted} />
    ) : null);

  const content = (
    <>
      {icon ? <Ionicons name={icon} size={22} color={variant === 'danger' ? c.dangerText : c.inkMuted} /> : null}
      <View style={styles.text}>
        <Text style={[styles.label, { color: tone }]}>{label}</Text>
        {detail ? <Text style={[styles.detail, { color: c.inkMuted }]}>{detail}</Text> : null}
      </View>
      {end ? (
        // A pressable row is the one control (its role and state describe a
        // trailing Switch); the end piece is then hidden from screen readers.
        <View
          accessibilityElementsHidden={Boolean(onPress)}
          importantForAccessibility={onPress ? 'no-hide-descendants' : 'auto'}
        >
          {end}
        </View>
      ) : null}
    </>
  );

  if (!onPress) {
    return (
      <View accessible accessibilityLabel={detail ? `${label}, ${detail}` : label} style={styles.row}>
        {content}
      </View>
    );
  }

  return (
    <Pressable
      onPress={onPress}
      accessibilityRole={accessibilityRole ?? (external ? 'link' : 'button')}
      accessibilityLabel={detail ? `${label}, ${detail}` : label}
      accessibilityHint={accessibilityHint ?? (external ? t('ui.externalHint') : undefined)}
      accessibilityState={accessibilityState}
      style={({ pressed }) => [styles.row, pressed && styles.dimmed]}
    >
      {content}
    </Pressable>
  );
}

const styles = StyleSheet.create({
  section: { gap: Spacing.two },
  title: { ...Type.secondaryStrong, textTransform: 'uppercase', letterSpacing: 1, paddingHorizontal: Spacing.one },
  group: { borderRadius: Radius.lg, overflow: 'hidden' },
  separator: { height: StyleSheet.hairlineWidth, marginLeft: Spacing.three },
  row: {
    minHeight: 56,
    flexDirection: 'row',
    alignItems: 'center',
    gap: Spacing.three,
    paddingHorizontal: Spacing.three,
    paddingVertical: Spacing.two,
  },
  text: { flex: 1, gap: Spacing.half },
  label: Type.bodyMedium,
  detail: Type.secondary,
  dimmed: { opacity: 0.7 },
});
