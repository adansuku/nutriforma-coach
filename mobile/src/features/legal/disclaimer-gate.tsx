import { useState } from 'react';
import { ScrollView, StyleSheet, Text, View } from 'react-native';
import { Button } from '@/components/ui/button';
import { Checkbox } from '@/components/ui/checkbox';
import { Radius, Spacing, TouchTarget, Type } from '@/constants/theme';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';
import { useTopInset } from '@/hooks/use-top-inset';
import { LegalLinks } from './legal-links';

type Props = { onAccept: () => void; loading?: boolean; action?: React.ReactNode };

// Shown before the first plan is generated: the medical disclaimer plus the
// explicit exclusion for eating disorders. Both boxes must be ticked.
export function DisclaimerGate({ onAccept, loading, action }: Props) {
  const c = useColors();
  const topInset = useTopInset();
  const [read, setRead] = useState(false);
  const [eating, setEating] = useState(false);

  return (
    <View style={{ flex: 1, backgroundColor: c.background }}>
      <View style={[styles.top, { paddingTop: topInset + Spacing.two }]}>{action}</View>
      <ScrollView contentContainerStyle={styles.body}>
        <Text accessibilityRole="header" style={[styles.title, { color: c.ink }]}>
          {t('legal.disclaimerTitle')}
        </Text>
        <View style={[styles.card, { backgroundColor: c.surface }]}>
          <Text style={[styles.text, { color: c.ink }]}>{t('legal.disclaimer')}</Text>
        </View>
        <Checkbox label={t('legal.acceptDisclaimer')} checked={read} onPress={() => setRead(!read)} />
        <Checkbox label={t('legal.acceptEating')} checked={eating} onPress={() => setEating(!eating)} />
        <LegalLinks />
      </ScrollView>
      <View style={styles.footer}>
        <Button label={t('legal.continue')} onPress={onAccept} disabled={!(read && eating)} loading={loading} fullWidth />
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  top: { paddingHorizontal: Spacing.screen, alignItems: 'flex-end', minHeight: TouchTarget },
  body: { paddingHorizontal: Spacing.screen, paddingVertical: Spacing.three, gap: Spacing.three },
  title: Type.title,
  card: { borderRadius: Radius.lg, padding: Spacing.three },
  text: Type.body,
  footer: { paddingHorizontal: Spacing.screen, paddingVertical: Spacing.three },
});
