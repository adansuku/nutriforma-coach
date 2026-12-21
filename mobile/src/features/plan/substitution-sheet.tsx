import { useState } from 'react';
import { Modal, Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import type { ErrorKind } from '@/api/client';
import { Button } from '@/components/ui/button';
import { Chip } from '@/components/ui/chip';
import { ErrorState } from '@/components/ui/error-state';
import { PhotoCard } from '@/components/ui/photo-card';
import { Skeleton, SkeletonBlock } from '@/components/ui/skeleton';
import { AppMaxWidth, Radius, Spacing, Type } from '@/constants/theme';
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
  busy: boolean;
  error: string | null;
  onClose: () => void;
  onConfirm: (id: string, reason: string | null) => void;
};

// Bottom sheet for "Cambiar": pick an alternative (1), optional reason (2) and
// confirm (3). The parent loads the alternatives and performs the write.
export function SubstitutionSheet({
  visible,
  title,
  alternatives,
  loadError,
  onRetry,
  reasons,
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

  return (
    <Modal visible transparent animationType="slide" onRequestClose={close}>
      <View style={styles.modal}>
        <Pressable
          style={[styles.backdrop, { backgroundColor: c.overlay }]}
          onPress={close}
          accessibilityLabel={t('common.cancel')}
        />
        <View style={[styles.sheet, { backgroundColor: c.background }]}>
          <Text style={[styles.title, { color: c.ink }]}>{title}</Text>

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
                  <View
                    key={alternative.id}
                    style={[styles.card, selected && { borderColor: c.green }]}
                  >
                    <PhotoCard
                      imageUrl={alternative.imageUrl ?? null}
                      title={alternative.title}
                      height={CARD_PHOTO}
                      onPress={() => setSelectedId(alternative.id)}
                    />
                    {alternative.subtitle ? (
                      <Text style={[styles.muted, { color: c.inkMuted }]}>{alternative.subtitle}</Text>
                    ) : null}
                  </View>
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

          <Button
            label={t('common.confirmChange')}
            onPress={() => selectedId && onConfirm(selectedId, reason)}
            disabled={!selectedId || busy || Boolean(loadError)}
            loading={busy}
            fullWidth
          />
          <Button label={t('common.cancel')} variant="tertiary" onPress={close} fullWidth />
        </View>
      </View>
    </Modal>
  );
}

const styles = StyleSheet.create({
  backdrop: {
    position: 'absolute',
    top: 0,
    left: 0,
    right: 0,
    bottom: 0,
  },
  modal: { flex: 1, justifyContent: 'flex-end' },
  sheet: {
    // Modals render outside the root width cap on web.
    width: '100%',
    maxWidth: AppMaxWidth,
    alignSelf: 'center',
    borderTopLeftRadius: Radius.lg,
    borderTopRightRadius: Radius.lg,
    paddingHorizontal: Spacing.screen,
    paddingTop: Spacing.three,
    paddingBottom: Spacing.five,
    gap: Spacing.two,
  },
  title: Type.subtitle,
  label: Type.secondaryStrong,
  muted: Type.secondary,
  error: Type.secondaryStrong,
  skeletonRow: { flexDirection: 'row', gap: Spacing.two },
  cards: { gap: Spacing.two, paddingVertical: Spacing.two },
  card: {
    width: CARD_WIDTH,
    borderRadius: Radius.lg,
    borderWidth: 2,
    borderColor: 'transparent',
    padding: Spacing.half,
    gap: Spacing.one,
  },
  reasons: { gap: Spacing.one },
  chips: { flexDirection: 'row', flexWrap: 'wrap', gap: Spacing.one },
});
