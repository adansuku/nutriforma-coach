import { useCallback, useState } from 'react';
import { ActivityIndicator, ScrollView, StyleSheet, Text, View } from 'react-native';
import { useFocusEffect } from 'expo-router';
import { ApiError } from '@/api/client';
import { getProfile, updateMealTimes } from '@/api/profile';
import type { MealType } from '@/api/profile';
import { Button } from '@/components/ui/button';
import { Field } from '@/components/ui/field';
import { Reveal } from '@/components/ui/reveal';
import { ScreenHeader } from '@/components/ui/screen-header';
import { Radius, Spacing, Type } from '@/constants/theme';
import { mealLabel } from '@/features/hoy/hoy';
import {
  changedMealTimes,
  draftFrom,
  MEAL_TIME_SLOTS,
  validateMealTimes,
  type MealTimesDraft,
} from '@/features/meal-times/meal-times';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';

// «Horario de comidas» (NUTRI-023), reachable from Perfil. Four HH:MM fields
// prefilled from `profile.meal_times` (the full schedule: defaults plus the
// athlete's overrides); saving sends only the slots that changed, so untouched
// defaults never become overrides. Hoy and Comida del día refetch on focus,
// so they re-sort by the new times.
export default function MealTimesScreen() {
  const c = useColors();

  const [draft, setDraft] = useState<MealTimesDraft>(draftFrom(undefined));
  // Schedule as last loaded or saved: the baseline for "what changed".
  const [loaded, setLoaded] = useState<MealTimesDraft>(draftFrom(undefined));
  const [loading, setLoading] = useState(true);
  const [loadError, setLoadError] = useState(false);
  const [invalid, setInvalid] = useState<MealType[]>([]);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [saved, setSaved] = useState(false);

  const load = useCallback(async () => {
    setLoadError(false);
    try {
      const profile = await getProfile();
      const schedule = draftFrom(profile?.meal_times);
      setDraft(schedule);
      setLoaded(schedule);
    } catch {
      setLoadError(true);
    } finally {
      setLoading(false);
    }
  }, []);

  // Reload on every focus (the screen stays mounted in the Tabs): coming back
  // shows the stored schedule, not a stale draft or an old «saved» notice.
  useFocusEffect(
    useCallback(() => {
      setInvalid([]);
      setError(null);
      setSaved(false);
      load();
    }, [load]),
  );

  const change = (slot: MealType, value: string) => {
    setDraft((current) => ({ ...current, [slot]: value }));
    setInvalid((current) => current.filter((item) => item !== slot));
    setSaved(false);
  };

  const submit = async () => {
    if (saving) return;
    setError(null);
    setSaved(false);
    const result = validateMealTimes(draft);
    if (!result.ok) {
      setInvalid(result.invalid);
      return;
    }
    setInvalid([]);
    const changes = changedMealTimes(loaded, result.values);
    if (Object.keys(changes).length === 0) {
      // Nothing to store: show the normalised values and confirm as usual.
      setDraft(result.values);
      setSaved(true);
      return;
    }
    setSaving(true);
    try {
      const profile = await updateMealTimes(changes);
      const schedule = draftFrom(profile.meal_times ?? result.values);
      setDraft(schedule);
      setLoaded(schedule);
      setSaved(true);
    } catch (e) {
      // 422 carries the backend's translated message; anything else is generic.
      setError(e instanceof ApiError && e.status === 422 ? e.message : t('mealtimes.saveError'));
    } finally {
      setSaving(false);
    }
  };

  return (
    <View style={[styles.screen, { backgroundColor: c.background }]}>
      {/* Loading and error keep the header, so «back» is always there (A7). */}
      <ScreenHeader title={t('mealtimes.title')} />
      {loading ? (
        <View style={styles.center}>
          <ActivityIndicator color={c.green} />
        </View>
      ) : loadError ? (
        <View style={styles.container}>
          <Text style={[styles.cardTitle, { color: c.ink }]}>{t('mealtimes.loadErrorTitle')}</Text>
          <Text style={[styles.muted, { color: c.inkMuted }]}>{t('mealtimes.loadErrorBody')}</Text>
          <Button label={t('mealtimes.retry')} onPress={() => { setLoading(true); load(); }} />
        </View>
      ) : (
        <ScrollView contentContainerStyle={styles.container} keyboardShouldPersistTaps="handled">
          <Text style={[styles.body, { color: c.inkMuted }]}>{t('mealtimes.intro')}</Text>

          <View style={[styles.card, { backgroundColor: c.surface }]}>
            {MEAL_TIME_SLOTS.map((slot) => {
              const wrong = invalid.includes(slot);

              return (
                <View key={slot} style={styles.field}>
                  <Field
                    label={mealLabel(slot)}
                    value={draft[slot]}
                    onChangeText={(value) => change(slot, value)}
                    placeholder={t('mealtimes.placeholder')}
                    keyboardType="numbers-and-punctuation"
                    inputMode="numeric"
                    maxLength={5}
                    autoCorrect={false}
                    returnKeyType="done"
                    onSubmitEditing={submit}
                    accessibilityHint={wrong ? t('mealtimes.invalid') : t('mealtimes.hint')}
                    style={[styles.input, { backgroundColor: c.background, color: c.ink }, wrong && { borderColor: c.danger }]}
                  />
                  {wrong ? (
                    <Text style={[styles.fieldError, { color: c.danger }]} accessibilityLiveRegion="polite">
                      {t('mealtimes.invalid')}
                    </Text>
                  ) : null}
                </View>
              );
            })}
            <Text style={[styles.muted, { color: c.inkMuted }]}>{t('mealtimes.hint')}</Text>
          </View>

          {error ? (
            <Text style={[styles.fieldError, { color: c.danger }]} accessibilityRole="alert" accessibilityLiveRegion="polite">
              {error}
            </Text>
          ) : null}

          {saved ? (
            <Reveal style={[styles.notice, { backgroundColor: c.greenSoft }]}>
              <Text style={[styles.noticeText, { color: c.greenText }]} accessibilityLiveRegion="polite">
                {t('mealtimes.saved')}
              </Text>
            </Reveal>
          ) : null}

          <Button label={t('mealtimes.save')} onPress={submit} loading={saving} fullWidth />
        </ScrollView>
      )}
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1 },
  center: { flex: 1, alignItems: 'center', justifyContent: 'center' },
  container: { padding: Spacing.three, gap: Spacing.three, paddingBottom: Spacing.five },
  card: { borderRadius: Radius.lg, padding: Spacing.three, gap: Spacing.three },
  cardTitle: Type.subtitle,
  field: { gap: Spacing.one },
  input: { minHeight: 56, borderRadius: Radius.md, paddingHorizontal: Spacing.three, borderWidth: 1, borderColor: 'transparent', ...Type.body },
  body: Type.body,
  muted: Type.secondary,
  fieldError: Type.secondaryStrong,
  notice: { borderRadius: Radius.md, padding: Spacing.three },
  noticeText: Type.secondaryStrong,
});
