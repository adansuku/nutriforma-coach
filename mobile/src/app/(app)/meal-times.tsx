import { useState } from 'react';
import { ScrollView, StyleSheet, Text, View } from 'react-native';
import { ApiError } from '@/api/client';
import { getProfile, updateMealTimes } from '@/api/profile';
import type { MealType } from '@/api/profile';
import { Button } from '@/components/ui/button';
import { Card } from '@/components/ui/card';
import { ErrorState } from '@/components/ui/error-state';
import { Field } from '@/components/ui/field';
import { InlineNotice } from '@/components/ui/inline-notice';
import { ScreenHeader } from '@/components/ui/screen-header';
import { SkeletonCard } from '@/components/ui/skeleton';
import { Spacing, Type } from '@/constants/theme';
import { mealLabel } from '@/features/hoy/hoy';
import {
  changedMealTimes,
  draftFrom,
  isDirtyDraft,
  maskMealTime,
  mergeDraft,
  MEAL_TIME_SLOTS,
  validateMealTimes,
  type MealTimesDraft,
} from '@/features/meal-times/meal-times';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';
import { useResource } from '@/hooks/use-resource';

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
  const [invalid, setInvalid] = useState<MealType[]>([]);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [saved, setSaved] = useState(false);

  // Reload on every focus (the screen stays mounted in the Tabs): coming back
  // shows the stored schedule and drops an old «saved» notice, but never
  // discards times typed and not saved yet (A38): those stay, flagged.
  const profile = useResource(
    async () => {
      const baseline = loaded;
      const schedule = draftFrom((await getProfile())?.meal_times);
      setDraft((current) => mergeDraft(current, baseline, schedule));
      setLoaded(schedule);
      if (!isDirtyDraft(draft, baseline)) {
        setInvalid([]);
        setError(null);
      }
      setSaved(false);
      return schedule;
    },
    [],
    { onFocus: true },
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
      const updated = await updateMealTimes(changes);
      const schedule = draftFrom(updated.meal_times ?? result.values);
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

  const dirty = isDirtyDraft(draft, loaded);

  const content = () => {
    if (profile.status === 'loading') return <SkeletonCard lines={4} />;
    if (profile.status === 'error') return <ErrorState kind={profile.kind} onRetry={profile.reload} />;

    return (
      <>
        <Text style={[styles.body, { color: c.inkMuted }]}>{t('mealtimes.intro')}</Text>

        <Card>
          {MEAL_TIME_SLOTS.map((slot) => {
            const wrong = invalid.includes(slot);
            return (
              <Field
                key={slot}
                label={mealLabel(slot)}
                value={draft[slot]}
                // A49: digits only, the «:» is put in while typing.
                onChangeText={(value) => change(slot, maskMealTime(value))}
                placeholder={t('mealtimes.placeholder')}
                keyboardType="number-pad"
                inputMode="numeric"
                maxLength={5}
                autoCorrect={false}
                returnKeyType="done"
                onSubmitEditing={submit}
                onSurface
                // The field announces its own error (A48); the format hint only without one.
                error={wrong ? t('mealtimes.invalid') : null}
                {...(wrong ? {} : { accessibilityHint: t('mealtimes.hint') })}
              />
            );
          })}
          <Text style={[styles.muted, { color: c.inkMuted }]}>{t('mealtimes.hint')}</Text>
        </Card>

        {dirty && !saving ? <InlineNotice tone="info" message={t('mealtimes.unsaved')} /> : null}
        {error ? <InlineNotice tone="danger" message={error} /> : null}
        {saved ? <InlineNotice tone="success" message={t('mealtimes.saved')} /> : null}

        <Button label={t('mealtimes.save')} onPress={submit} loading={saving} fullWidth />
      </>
    );
  };

  // The header stays in every state, so «back» is always there (A7).
  return (
    <View style={[styles.screen, { backgroundColor: c.background }]}>
      <ScreenHeader title={t('mealtimes.title')} />
      <ScrollView contentContainerStyle={styles.container} keyboardShouldPersistTaps="handled">
        {content()}
      </ScrollView>
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1 },
  container: { paddingHorizontal: Spacing.screen, paddingTop: Spacing.two, gap: Spacing.three, paddingBottom: Spacing.five },
  body: Type.body,
  muted: Type.secondary,
});
