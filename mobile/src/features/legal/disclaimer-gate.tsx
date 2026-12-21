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
    <View style={[styles.screen, { backgroundColor: c.background }]}>
      {/* A21: the title is read first; the top action («Cerrar sesión») stays
          drawn at the top but comes last in the tree, so a screen reader and
          the web tab order reach it after the content. */}
      <ScrollView contentContainerStyle={[styles.body, { paddingTop: topInset + Spacing.two + TouchTarget }]}>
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
      {action ? (
        <View style={[styles.top, { paddingTop: topInset + Spacing.two, backgroundColor: c.background }]} testID="disclaimer-top-action">
          {action}
        </View>
      ) : null}
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1 },
  top: {
    position: 'absolute',
    top: 0,
    left: 0,
    right: 0,
    paddingHorizontal: Spacing.screen,
    alignItems: 'flex-end',
    minHeight: TouchTarget,
  },
  body: { paddingHorizontal: Spacing.screen, paddingBottom: Spacing.three, gap: Spacing.three },
  title: Type.title,
  card: { borderRadius: Radius.lg, padding: Spacing.three },
  text: Type.body,
  footer: { paddingHorizontal: Spacing.screen, paddingVertical: Spacing.three },
});
