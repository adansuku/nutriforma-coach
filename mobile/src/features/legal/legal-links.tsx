import { Linking, StyleSheet, Text, View } from 'react-native';
import { useState } from 'react';
import { TextButton } from '@/components/ui/text-button';
import { Spacing, Type } from '@/constants/theme';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';
import { LEGAL_URLS } from './legal';

// Terms and privacy links (stores require them to be reachable in the app).
export function LegalLinks() {
  const c = useColors();
  const [failed, setFailed] = useState(false);

  const open = async (url: string) => {
    setFailed(false);
    try {
      await Linking.openURL(url);
    } catch {
      setFailed(true);
    }
  };

  return (
    <View style={styles.wrap}>
      <View style={styles.row}>
        <TextButton label={t('legal.terms')} onPress={() => open(LEGAL_URLS.terms)} />
        <TextButton label={t('legal.privacy')} onPress={() => open(LEGAL_URLS.privacy)} />
      </View>
      {failed && (
        <Text accessibilityRole="alert" style={[styles.error, { color: c.danger }]}>
          {t('legal.linkError')}
        </Text>
      )}
    </View>
  );
}

const styles = StyleSheet.create({
  wrap: { gap: Spacing.one },
  row: { flexDirection: 'row', flexWrap: 'wrap', justifyContent: 'center' },
  error: { ...Type.secondaryStrong, textAlign: 'center' },
});
