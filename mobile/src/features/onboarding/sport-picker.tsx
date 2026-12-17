import { Ionicons } from '@expo/vector-icons';
import { useState, type ComponentProps } from 'react';
import { ActivityIndicator, Pressable, StyleSheet, Text, View } from 'react-native';
import type { Sport } from '@/api/sports';
import { Button } from '@/components/ui/button';
import { Field } from '@/components/ui/field';
import { Radius, Spacing, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';
import { t } from '@/i18n';

/** The search box only helps once the grid no longer fits at a glance. */
const SEARCH_THRESHOLD = 8;

type IconName = ComponentProps<typeof Ionicons>['name'];

// Icons are configured on the backend: an unknown glyph must not leave a hole.
export function sportIcon(name: string): IconName {
  return name in Ionicons.glyphMap ? (name as IconName) : 'fitness-outline';
}

// Accent and case insensitive: «padel» finds «Pádel».
function searchable(text: string): string {
  return text.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().trim();
}

type Props = {
  sports: Sport[];
  status: 'loading' | 'error' | 'ready';
  onRetry: () => void;
  value: string | null;
  onChange: (key: string) => void;
  /** Sport already stored in the profile; kept selectable if no longer listed. */
  storedValue?: string | null;
  /** Sits on a surface card: idle tiles and search take the background token. */
  onSurface?: boolean;
};

type TileProps = { name: string; icon: IconName; selected: boolean; onPress: () => void; onSurface?: boolean };

function SportTile({ name, icon, selected, onPress, onSurface }: TileProps) {
  const c = useColors();

  return (
    <Pressable
      onPress={onPress}
      accessibilityRole="radio"
      accessibilityLabel={name}
      accessibilityState={{ selected }}
      aria-checked={selected}
      style={({ pressed }) => [
        styles.tile,
        { backgroundColor: selected ? c.greenSoftStrong : onSurface ? c.background : c.surface },
        pressed && styles.dimmed,
      ]}
    >
      <Ionicons name={icon} size={28} color={selected ? c.greenText : c.inkMuted} />
      <Text style={[styles.name, { color: selected ? c.greenText : c.ink }]}>{name}</Text>
    </Pressable>
  );
}

// Single-choice grid of the configured sports (NUTRI-108), in the API's order.
export function SportPicker({ sports, status, onRetry, value, onChange, storedValue, onSurface }: Props) {
  const c = useColors();
  const [query, setQuery] = useState('');

  if (status === 'loading') {
    return <ActivityIndicator color={c.green} accessibilityLabel={t('onboarding.sportLoading')} />;
  }

  if (status === 'error') {
    return (
      <View style={styles.wrap}>
        <Text accessibilityRole="alert" style={[styles.message, { color: c.danger }]}>
          {t('onboarding.sportError')}
        </Text>
        <Button label={t('onboarding.sportRetry')} variant="tertiary" onPress={onRetry} />
      </View>
    );
  }

  const searching = sports.length > SEARCH_THRESHOLD;
  const needle = searching ? searchable(query) : '';
  const matches = sports.filter((sport) => searchable(sport.name).includes(needle));
  const unlisted = storedValue && !sports.some((sport) => sport.key === storedValue) ? storedValue : null;

  return (
    <View style={styles.wrap}>
      {searching && (
        <Field
          label={t('onboarding.sportSearch')}
          value={query}
          onChangeText={setQuery}
          autoCapitalize="none"
          autoCorrect={false}
          onSurface={onSurface}
        />
      )}
      <View style={styles.grid} accessibilityRole="radiogroup" accessibilityLabel={t('onboarding.sportTitle')}>
        {unlisted && (
          <SportTile
            name={t('onboarding.sportCurrent')}
            icon="bookmark-outline"
            selected={value === unlisted}
            onPress={() => onChange(unlisted)}
            onSurface={onSurface}
          />
        )}
        {matches.map((sport) => (
          <SportTile
            key={sport.key}
            name={sport.name}
            icon={sportIcon(sport.icon)}
            selected={value === sport.key}
            onPress={() => onChange(sport.key)}
            onSurface={onSurface}
          />
        ))}
      </View>
      {matches.length === 0 && (
        <Text style={[styles.message, { color: c.inkMuted }]}>{t('onboarding.sportNoResults')}</Text>
      )}
    </View>
  );
}

const styles = StyleSheet.create({
  wrap: { gap: Spacing.two },
  grid: { flexDirection: 'row', flexWrap: 'wrap', justifyContent: 'space-between', rowGap: Spacing.two },
  tile: {
    width: '48.5%',
    minHeight: 96,
    alignItems: 'center',
    justifyContent: 'center',
    gap: Spacing.one,
    padding: Spacing.two,
    borderRadius: Radius.md,
  },
  name: { ...Type.secondaryStrong, textAlign: 'center' },
  message: Type.secondary,
  dimmed: { opacity: 0.6 },
});
