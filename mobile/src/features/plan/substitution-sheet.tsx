import { Ionicons } from '@expo/vector-icons';
import { useState } from 'react';
import { Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import type { ErrorKind } from '@/api/client';
import { Button } from '@/components/ui/button';
import { Chip } from '@/components/ui/chip';
import { ErrorState } from '@/components/ui/error-state';
import { PhotoCard, type PhotoKind } from '@/components/ui/photo-card';
import { Sheet } from '@/components/ui/sheet';
import { Skeleton, SkeletonBlock } from '@/components/ui/skeleton';
import { Pressed, Radius, Spacing, Type } from '@/constants/theme';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';

const CARD_WIDTH = 160;
const CARD_PHOTO = 132;

export type Alternative = {
  id: string;
  title: string;
  subtitle?: string;
  imageUrl?: string | null;
};

type Props = {
  visible: boolean;
  title: string;
  /** Null while loading. */
  alternatives: Alternative[] | null;
  /** The alternatives failed to load (B31): an error with Reintentar, never «No hay alternativas». */
  loadError?: ErrorKind | null;
  onRetry?: () => void;
  reasons: { value: string; label: string }[];
  /** What the alternatives are; picks the icon of a card without photo. */
  kind?: PhotoKind;
  busy: boolean;
  error: string | null;
  onClose: () => void;
  onConfirm: (id: string, reason: string | null) => void;
};

// Bottom sheet for "Cambiar": pick an alternative (1), optional reason (2) and
// confirm (3). The parent loads the alternatives and performs the write. Built
// on `Sheet` (B32, T1, T5): `overlay` veil that is a «Cerrar» button, no motion
// under Reduce Motion. The picked card has a check and is announced as
// selected, titles get three lines so similar names stay apart, and until one
// is picked a line says why «Confirmar cambio» is disabled.
export function SubstitutionSheet({
  visible,
  title,
  alternatives,
  loadError,
  onRetry,
  reasons,
  kind,
  busy,
  error,
  onClose,
  onConfirm,
}: Props) {
  const c = useColors();
  const [selectedId, setSelectedId] = useState<string | null>(null);
  const [reason, setReason] = useState<string | null>(null);

  if (!visible) return null;

  const close = () => {
    setSelectedId(null);
    setReason(null);
    onClose();
  };
  const choosable = !loadError && alternatives !== null && alternatives.length > 0;

  return (
    <Sheet visible onClose={close} title={title}>
      {loadError ? (
        <ErrorState kind={loadError} title={t('substitution.alternativesError')} onRetry={onRetry} />
      ) : alternatives === null ? (
        <Skeleton style={styles.cards}>
          <View style={styles.skeletonRow}>
            <SkeletonBlock width={CARD_WIDTH} height={CARD_PHOTO} radius={Radius.lg} onBackground />
            <SkeletonBlock width={CARD_WIDTH} height={CARD_PHOTO} radius={Radius.lg} onBackground />
          </View>
        </Skeleton>
      ) : alternatives.length === 0 ? (
        <Text style={[styles.muted, { color: c.inkMuted }]}>{t('common.noAlternatives')}</Text>
      ) : (
        <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={styles.cards}>
          {alternatives.map((alternative) => {
            const selected = alternative.id === selectedId;
            return (
              <Pressable
                key={alternative.id}
                onPress={() => setSelectedId(alternative.id)}
                accessibilityRole="button"
                accessibilityLabel={
                  alternative.subtitle ? `${alternative.title}. ${alternative.subtitle}` : alternative.title
                }
                accessibilityState={{ selected }}
                style={({ pressed }) => [
                  styles.card,
                  { borderColor: selected ? c.green : 'transparent' },
                  pressed && styles.pressed,
                ]}
              >
                <PhotoCard
                  imageUrl={alternative.imageUrl ?? null}
                  title={alternative.title}
                  kind={kind}
                  compact
                  height={CARD_PHOTO}
                />
                {selected ? (
                  <View testID="alternative-selected" style={[styles.check, { backgroundColor: c.background }]}>
                    <Ionicons name="checkmark-circle" size={28} color={c.green} />
                  </View>
                ) : null}
                {alternative.subtitle ? (
                  <Text style={[styles.muted, { color: c.inkMuted }]}>{alternative.subtitle}</Text>
                ) : null}
              </Pressable>
            );
          })}
        </ScrollView>
      )}

      <View style={styles.reasons}>
        <Text style={[styles.label, { color: c.inkMuted }]}>{t('change.reason')}</Text>
        <View style={styles.chips}>
          {reasons.map((option) => (
            <Chip
              key={option.value}
              label={option.label}
              selected={reason === option.value}
              onPress={() => setReason(reason === option.value ? null : option.value)}
            />
          ))}
        </View>
      </View>

      {error ? (
        <Text style={[styles.error, { color: c.dangerText }]} accessibilityRole="alert">
          {error}
        </Text>
      ) : null}

      {choosable && !selectedId ? (
        <Text style={[styles.muted, { color: c.inkMuted }]}>{t('substitution.pickHint')}</Text>
      ) : null}
      <Button
        label={t('common.confirmChange')}
        onPress={() => selectedId && onConfirm(selectedId, reason)}
        disabled={!selectedId || busy || Boolean(loadError)}
        accessibilityHint={choosable && !selectedId ? t('substitution.pickHint') : undefined}
        loading={busy}
        fullWidth
      />
      <Button label={t('common.cancel')} variant="tertiary" onPress={close} fullWidth />
    </Sheet>
  );
}

const styles = StyleSheet.create({
  label: Type.secondaryStrong,
  muted: Type.secondary,
  error: Type.secondaryStrong,
  skeletonRow: { flexDirection: 'row', gap: Spacing.two },
  cards: { gap: Spacing.two, paddingVertical: Spacing.two },
  card: {
    width: CARD_WIDTH,
    borderRadius: Radius.lg,
    borderWidth: 2,
    padding: Spacing.half,
    gap: Spacing.one,
  },
  check: {
    position: 'absolute',
    top: Spacing.two,
    right: Spacing.two,
    borderRadius: Radius.pill,
  },
  pressed: Pressed,
  reasons: { gap: Spacing.one },
  chips: { flexDirection: 'row', flexWrap: 'wrap', gap: Spacing.one },
});
