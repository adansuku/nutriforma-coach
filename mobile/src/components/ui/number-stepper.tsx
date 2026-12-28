import { Ionicons } from '@expo/vector-icons';
import { useState } from 'react';
import { Platform, Pressable, StyleSheet, Text, TextInput, View } from 'react-native';
import { ButtonHeight, Disabled, Pressed, Radius, Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { t } from '@/i18n';
import { decimalsOf, formatDecimal, parseDecimal, sanitizeDecimal } from '@/lib/masks';
import { useFocusRing } from './focus-ring';

type Props = {
  /** Visible label over the field, and the field's accessible name. */
  label: string;
  /** Current number, or null while empty / not a number yet. */
  value: number | null;
  /** Every keystroke that changes the number, and every −/+ press. */
  onChange: (value: number | null) => void;
  /** Amount of each −/+ press; also fixes the decimals (0.1 → one). */
  step: number;
  min?: number;
  max?: number;
  /** Shown after the number and read in the −/+ labels («Restar 0,1 kg»). */
  unit?: string;
  /** Why the value is not accepted; shown under the field and announced. */
  error?: string | null;
  /** Sits on a surface card: the field takes the background token. */
  onSurface?: boolean;
};

const clamp = (value: number, min?: number, max?: number) =>
  Math.min(max ?? Number.POSITIVE_INFINITY, Math.max(min ?? Number.NEGATIVE_INFINITY, value));

/**
 * Decimal field with −/+ at its sides (NUTRI-113, C2). The field is always
 * there and always editable: typing «81,5» works keystroke by keystroke (a
 * comma or a dot), the keyboard never closes, and −/+ nudge by `step` for the
 * small changes. Shown with the locale's decimal mark.
 */
export function NumberStepper({ label, value, onChange, step, min, max, unit, error, onSurface }: Props) {
  const c = useColors();
  const decimals = decimalsOf(step);
  const [text, setText] = useState(value === null ? '' : formatDecimal(value, decimals));
  const [shown, setShown] = useState(value);
  const [focused, setFocused] = useState(false);

  // The parent changed the number (−/+ or a reset): show it, unless it is just
  // what is being typed («81,» is already 81).
  if (value !== shown) {
    setShown(value);
    if (value !== parseDecimal(text)) setText(value === null ? '' : formatDecimal(value, decimals));
  }

  const type = (next: string) => {
    const clean = sanitizeDecimal(next, decimals);
    setText(clean);
    const parsed = parseDecimal(clean);
    setShown(parsed);
    if (parsed !== value) onChange(parsed);
  };

  const nudge = (direction: 1 | -1) => {
    if (value === null) return;
    const next = clamp(Number((value + direction * step).toFixed(decimals)), min, max);
    setText(formatDecimal(next, decimals));
    setShown(next);
    onChange(next);
  };

  const stepText = formatDecimal(step, decimals);
  const params = { step: stepText, unit: unit ?? '' };
  const borderColor = error ? c.danger : focused ? c.greenText : 'transparent';

  return (
    <View style={styles.wrap}>
      <Text style={[styles.label, { color: c.ink }]}>{label}</Text>
      <View style={styles.row}>
        <StepButton
          icon="remove"
          label={t('ui.stepper.decrease', params).trim()}
          disabled={value === null || (min !== undefined && value <= min)}
          onPress={() => nudge(-1)}
        />
        <View style={[styles.field, { backgroundColor: onSurface ? c.background : c.surface, borderColor }]}>
          <TextInput
            value={text}
            onChangeText={type}
            onFocus={() => setFocused(true)}
            onBlur={() => {
              setFocused(false);
              // Tidy what was typed («81,» → «81», «81.5» → «81,5»).
              if (value !== null) setText(formatDecimal(value, decimals));
            }}
            keyboardType="decimal-pad"
            inputMode="decimal"
            accessibilityLabel={unit ? `${label}, ${unit}` : label}
            accessibilityHint={error ?? undefined}
            style={[styles.input, { color: c.ink }, Platform.OS === 'web' && styles.noOutline]}
          />
          {unit ? (
            <Text style={[styles.unit, { color: c.inkMuted }]} accessibilityElementsHidden importantForAccessibility="no">
              {unit}
            </Text>
          ) : null}
        </View>
        <StepButton
          icon="add"
          label={t('ui.stepper.increase', params).trim()}
          disabled={value === null || (max !== undefined && value >= max)}
          onPress={() => nudge(1)}
        />
      </View>
      {error ? (
        <Text role="alert" accessibilityLiveRegion="polite" style={[styles.error, { color: c.dangerText }]}>
          {error}
        </Text>
      ) : null}
    </View>
  );
}

type StepButtonProps = {
  icon: 'add' | 'remove';
  label: string;
  disabled: boolean;
  onPress: () => void;
};

function StepButton({ icon, label, disabled, onPress }: StepButtonProps) {
  const c = useColors();
  const focus = useFocusRing();

  return (
    <Pressable
      onPress={onPress}
      disabled={disabled}
      accessibilityRole="button"
      accessibilityLabel={label}
      accessibilityState={{ disabled }}
      onFocus={focus.onFocus}
      onBlur={focus.onBlur}
      style={({ pressed }) => [
        styles.button,
        { backgroundColor: c.surface },
        disabled ? styles.disabled : pressed && styles.pressed,
        focus.ring,
      ]}
    >
      <Ionicons name={icon} size={28} color={c.ink} />
    </Pressable>
  );
}

const styles = StyleSheet.create({
  wrap: { gap: Spacing.one },
  label: Type.secondaryStrong,
  row: { flexDirection: 'row', alignItems: 'center', gap: Spacing.two },
  field: {
    flex: 1,
    minHeight: ButtonHeight,
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'center',
    gap: Spacing.one,
    borderRadius: Radius.md,
    borderWidth: 2,
    paddingHorizontal: Spacing.three,
  },
  input: { ...Type.subtitle, flexShrink: 1, minWidth: 48, textAlign: 'center', paddingVertical: Spacing.two },
  noOutline: { outlineWidth: 0 },
  unit: Type.bodyMedium,
  button: {
    width: ButtonHeight,
    height: ButtonHeight,
    borderRadius: Radius.pill,
    alignItems: 'center',
    justifyContent: 'center',
  },
  error: Type.secondaryStrong,
  pressed: Pressed,
  disabled: Disabled,
});
