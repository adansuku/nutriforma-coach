import { useState } from 'react';
import { AccessibilityInfo, Platform, StyleSheet, Text, View } from 'react-native';
import { ApiError } from '@/api/client';
import type { NutritionPlan, TrainingPlan } from '@/api/plans';
import { Button } from '@/components/ui/button';
import { Reveal } from '@/components/ui/reveal';
import { Spacing, Type } from '@/constants/theme';
import { openPlanPdf, pdfRange } from '@/features/plan/plan-pdf';
import { useInFlight } from '@/features/plan/use-in-flight';
import { useColors } from '@/hooks/use-colors';
import { t } from '@/i18n';

type Props = { plans: (TrainingPlan | NutritionPlan | null)[] };

const KEY = 'pdf';

// PDF of the week on screen (NUTRI-039): opens it on web, shares it on a phone.
export function WeekPdfButton({ plans }: Props) {
  const c = useColors();
  const { busy, start, finish } = useInFlight();
  const [error, setError] = useState<string | null>(null);
  const loading = busy.has(KEY);
  const web = Platform.OS === 'web';

  const open = async () => {
    if (!start(KEY)) return;
    setError(null);
    AccessibilityInfo.announceForAccessibility(t('pdf.preparing'));
    try {
      await openPlanPdf(pdfRange(plans));
    } catch (e) {
      // 422 carries the translated reason (nothing planned in the week).
      const message = e instanceof ApiError && e.status === 422 ? e.message : t('pdf.error');
      setError(message);
      // iOS has no live regions; the others read the alert below.
      if (Platform.OS === 'ios') AccessibilityInfo.announceForAccessibility(message);
    } finally {
      finish(KEY);
    }
  };

  return (
    <View style={styles.block}>
      <Button
        label={t(web ? 'pdf.openAction' : 'pdf.shareAction')}
        accessibilityLabel={loading ? t('pdf.preparing') : undefined}
        accessibilityHint={t(web ? 'pdf.openHint' : 'pdf.shareHint')}
        variant="tertiary"
        onPress={open}
        loading={loading}
        fullWidth
      />
      {error ? (
        <Reveal>
          <Text
            style={[styles.error, { color: c.danger }]}
            accessibilityRole="alert"
            accessibilityLiveRegion="polite"
          >
            {error}
          </Text>
        </Reveal>
      ) : null}
    </View>
  );
}

const styles = StyleSheet.create({
  block: { gap: Spacing.two },
  error: Type.secondaryStrong,
});
