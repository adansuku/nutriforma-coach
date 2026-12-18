import { useCallback, useRef, useState } from 'react';
import { ActivityIndicator, ScrollView, StyleSheet, Text, View } from 'react-native';
import { useFocusEffect } from 'expo-router';
import { ApiError } from '@/api/client';
import { getProfile, updateProfile } from '@/api/profile';
import { useAuth } from '@/auth/context';
import { Button } from '@/components/ui/button';
import { Field } from '@/components/ui/field';
import { MultiOptionGroup } from '@/components/ui/multi-option-group';
import { OptionGroup } from '@/components/ui/option-group';
import { Reveal } from '@/components/ui/reveal';
import { ScreenHeader } from '@/components/ui/screen-header';
import { TextButton } from '@/components/ui/text-button';
import { ALLERGIES, DIET_PREFS, EQUIPMENT, GOAL, LEVEL, SEX, translateOptions } from '@/constants/profile-options';
import { Radius, Spacing, Type } from '@/constants/theme';
import { isCoachManaged } from '@/features/coach/invitation';
import { t, type Key } from '@/i18n';
import { useColors } from '@/hooks/use-colors';
import {
  changedPayload,
  draftFromProfile,
  EMPTY_DRAFT,
  FOOD_AVERSIONS_MAX,
  SECONDARY_GOAL_MAX,
  isNumericKey,
  isValidNumber,
  rangeError,
  sameValue,
  type Draft,
  type DraftKey,
  type NumericKey,
} from './fields';
import { SportPicker } from './sport-picker';
import { useSports } from './use-sports';

type SectionId = 'data' | 'goal' | 'training' | 'diet';

const SECTIONS: Record<SectionId, { title: Key; keys: DraftKey[] }> = {
  data: { title: 'profile.sectionData', keys: ['sex', 'age', 'weight', 'height', 'body_fat_pct'] },
  goal: { title: 'profile.sectionGoal', keys: ['goal', 'secondary_goal'] },
  training: { title: 'profile.sectionTraining', keys: ['sport', 'level', 'days_per_week', 'session_minutes', 'equipment'] },
  diet: { title: 'profile.sectionDiet', keys: ['diet_prefs', 'allergies', 'food_aversions'] },
};

const ALL_KEYS = Object.keys(EMPTY_DRAFT) as DraftKey[];

type Feedback = { section: SectionId; error?: string } | null;

// Edit the profile from the Profile tab: every field in place, grouped in
// sections that save on their own, sending only what changed (NUTRI-106).
export default function EditProfileScreen() {
  const c = useColors();
  const { user, refreshProfile } = useAuth();
  const sports = useSports();

  const [status, setStatus] = useState<'loading' | 'error' | 'ready'>('loading');
  // Values as last loaded or saved: the baseline for "what changed".
  const [saved, setSaved] = useState<Draft>(EMPTY_DRAFT);
  const [draft, setDraft] = useState<Draft>(EMPTY_DRAFT);
  const [saving, setSaving] = useState<SectionId | null>(null);
  const [feedback, setFeedback] = useState<Feedback>(null);
  const [sportsOpen, setSportsOpen] = useState(false);
  const savingRef = useRef(false);
  const loadId = useRef(0);

  const load = useCallback(async () => {
    const id = ++loadId.current;
    setStatus('loading');
    try {
      const profile = await getProfile();
      if (id !== loadId.current) return;
      if (!profile) {
        setStatus('error');
        return;
      }
      const values = draftFromProfile(profile);
      setSaved(values);
      setDraft(values);
      setStatus('ready');
    } catch {
      if (id === loadId.current) setStatus('error');
    }
  }, []);

  // The screen stays mounted in the Tabs: every visit starts from the stored
  // profile, so unsaved drafts are dropped on leaving.
  useFocusEffect(
    useCallback(() => {
      setFeedback(null);
      setSportsOpen(false);
      load();
    }, [load]),
  );

  const change = <K extends DraftKey>(key: K, value: Draft[K]) => {
    setDraft((current) => ({ ...current, [key]: value }));
    setFeedback(null);
  };

  const changedKeys = (section: SectionId) => SECTIONS[section].keys.filter((key) => !sameValue(key, draft, saved));

  const discard = (section: SectionId) => {
    setDraft((current) => ({
      ...current,
      ...Object.fromEntries(SECTIONS[section].keys.map((key) => [key, saved[key]])),
    }));
    setFeedback(null);
    if (section === 'training') setSportsOpen(false);
  };

  const save = async (section: SectionId) => {
    if (savingRef.current) return;
    savingRef.current = true;
    setSaving(section);
    setFeedback(null);
    const sent = draft;
    const visit = loadId.current;
    try {
      const profile = await updateProfile(changedPayload(sent, changedKeys(section)));
      // Left and came back meanwhile: the reload may have read the profile
      // before this write, so read it again instead of merging.
      if (visit !== loadId.current) {
        await Promise.all([load(), refreshProfile()]);
        return;
      }
      const fresh = draftFromProfile(profile);
      // Keep what is still unsaved: other sections' drafts, and anything
      // edited while this request was in flight.
      setDraft((current) => {
        const untouched = ALL_KEYS.filter((key) =>
          sameValue(key, current, SECTIONS[section].keys.includes(key) ? sent : saved),
        );
        return { ...current, ...Object.fromEntries(untouched.map((key) => [key, fresh[key]])) };
      });
      setSaved(fresh);
      if (section === 'training') setSportsOpen(false);
      setFeedback({ section });
      await refreshProfile();
    } catch (e) {
      // A 422 carries the backend's translated reason (e.g. an unknown diet value).
      const error = e instanceof ApiError && e.status === 422 ? e.message : t('profile.editSaveError');
      setFeedback({ section, error });
    } finally {
      savingRef.current = false;
      setSaving(null);
    }
  };

  const numberField = (key: NumericKey, label: Key, placeholder: string) => (
    <Field
      label={t(label)}
      value={draft[key]}
      onChangeText={(value) => change(key, value)}
      keyboardType="numeric"
      placeholder={placeholder}
      autoCapitalize="none"
      error={rangeError(key, draft[key], { emptyIsError: true })}
      onSurface
    />
  );

  const section = (id: SectionId, children: React.ReactNode) => {
    const title = t(SECTIONS[id].title);
    const changed = changedKeys(id);
    const invalid = changed.some((key) => isNumericKey(key) && !isValidNumber(key, draft[key]));
    const own = feedback?.section === id ? feedback : null;
    // Aversions and the secondary goal alone never regenerate the week: the generators ignore them.
    const regenerates = changed.some((key) => key !== 'food_aversions' && key !== 'secondary_goal');
    const notice: Key | null = isCoachManaged(user)
      ? 'profile.editCoachNotice'
      : regenerates ? 'profile.editPlanNotice' : null;

    return (
      <View style={[styles.card, { backgroundColor: c.surface }]}>
        <Text accessibilityRole="header" style={[styles.heading, { color: c.ink }]}>{title}</Text>
        {children}

        {own?.error ? (
          <Text role="alert" accessibilityLiveRegion="polite" style={[styles.error, { color: c.danger }]}>
            {own.error}
          </Text>
        ) : null}

        {changed.length > 0 ? (
          <Reveal style={styles.actions}>
            {notice ? (
              <Text accessibilityLiveRegion="polite" style={[styles.help, { color: c.inkMuted }]}>{t(notice)}</Text>
            ) : null}
            <Button
              label={t('profile.editSave')}
              accessibilityLabel={t('profile.editSaveSection', { section: title })}
              onPress={() => save(id)}
              loading={saving === id}
              disabled={invalid || (saving !== null && saving !== id)}
              fullWidth
            />
            <TextButton
              label={t('profile.editDiscard')}
              accessibilityLabel={t('profile.editDiscardSection', { section: title })}
              onPress={() => discard(id)}
              tone="muted"
              disabled={saving === id}
            />
          </Reveal>
        ) : own && !own.error ? (
          <Reveal style={[styles.saved, { backgroundColor: c.greenSoft }]}>
            <Text accessibilityLiveRegion="polite" style={[styles.error, { color: c.greenText }]}>
              {t('profile.editSaved')}
            </Text>
          </Reveal>
        ) : null}
      </View>
    );
  };

  const selectedSport = sports.sports.find((sport) => sport.key === draft.sport);

  const content = () => {
    if (status === 'loading') {
      return (
        <View style={styles.center}>
          <ActivityIndicator color={c.green} />
        </View>
      );
    }
    if (status === 'error') {
      return (
        <View style={styles.body}>
          <Text role="alert" style={[styles.help, { color: c.inkMuted }]}>{t('profile.editLoadError')}</Text>
          <Button label={t('profile.editRetry')} onPress={load} />
        </View>
      );
    }

    return (
      <ScrollView contentContainerStyle={styles.body} keyboardShouldPersistTaps="handled">
        {section(
          'data',
          <>
            <OptionGroup label={t('profile.sexLabel')} options={SEX} value={draft.sex} onChange={(v) => change('sex', v)} onSurface />
            <Text style={[styles.help, { color: c.inkMuted }]}>{t('onboarding.sexHelp')}</Text>
            {numberField('age', 'onboarding.ageLabel', '30')}
            {numberField('weight', 'onboarding.weightLabel', '75')}
            {numberField('height', 'onboarding.heightLabel', '175')}
            {numberField('body_fat_pct', 'onboarding.bodyFatLabel', '—')}
          </>,
        )}

        {section(
          'goal',
          <>
            <OptionGroup label={t('onboarding.goalTitle')} options={GOAL} value={draft.goal} onChange={(v) => change('goal', v)} onSurface />
            <Field
              label={t('onboarding.secondaryGoalLabel')}
              value={draft.secondary_goal}
              onChangeText={(v) => change('secondary_goal', v)}
              placeholder={t('onboarding.secondaryGoalPlaceholder')}
              multiline
              maxLength={SECONDARY_GOAL_MAX}
              autoCapitalize="sentences"
              onSurface
            />
          </>,
        )}

        {section(
          'training',
          <>
            <View style={styles.group}>
              <Text style={[styles.label, { color: c.ink }]}>{t('profile.sportLabel')}</Text>
              <Text style={[styles.sportName, { color: c.ink }]}>
                {sports.status === 'loading' ? t('common.unknown') : (selectedSport?.name ?? t('onboarding.sportCurrent'))}
              </Text>
              <TextButton
                label={t(sportsOpen ? 'profile.sportHide' : 'profile.sportChange')}
                onPress={() => setSportsOpen((open) => !open)}
              />
              {sportsOpen ? (
                <Reveal>
                  <SportPicker
                    sports={sports.sports}
                    status={sports.status}
                    onRetry={sports.retry}
                    value={draft.sport}
                    onChange={(v) => change('sport', v)}
                    storedValue={saved.sport}
                    onSurface
                  />
                </Reveal>
              ) : null}
              {selectedSport && !selectedSport.engine_supported ? (
                <Text accessibilityLiveRegion="polite" style={[styles.help, { color: c.inkMuted }]}>
                  {t('onboarding.sportGeneralPlanHint')}
                </Text>
              ) : null}
            </View>
            <OptionGroup label={t('profile.levelLabel')} options={LEVEL} value={draft.level} onChange={(v) => change('level', v)} onSurface />
            {numberField('days_per_week', 'onboarding.daysLabel', '4')}
            {numberField('session_minutes', 'onboarding.minutesLabel', '45')}
            <OptionGroup label={t('profile.equipmentLabel')} options={EQUIPMENT} value={draft.equipment} onChange={(v) => change('equipment', v)} onSurface />
          </>,
        )}

        {section(
          'diet',
          <>
            <MultiOptionGroup
              label={t('onboarding.dietLabel')}
              options={translateOptions(DIET_PREFS)}
              values={draft.diet_prefs}
              onChange={(v) => change('diet_prefs', v)}
              onSurface
            />
            <MultiOptionGroup
              label={t('onboarding.allergiesLabel')}
              options={translateOptions(ALLERGIES)}
              values={draft.allergies}
              onChange={(v) => change('allergies', v)}
              onSurface
            />
            <Field
              label={t('onboarding.aversionsLabel')}
              value={draft.food_aversions}
              onChangeText={(v) => change('food_aversions', v)}
              placeholder={t('onboarding.aversionsPlaceholder')}
              multiline
              maxLength={FOOD_AVERSIONS_MAX}
              autoCapitalize="sentences"
              onSurface
            />
          </>,
        )}
      </ScrollView>
    );
  };

  return (
    <View style={[styles.screen, { backgroundColor: c.background }]}>
      <View style={styles.header}>
        <ScreenHeader title={t('profile.edit')} />
      </View>
      {content()}
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1 },
  center: { flex: 1, alignItems: 'center', justifyContent: 'center' },
  header: { paddingTop: Spacing.five, paddingHorizontal: Spacing.three },
  body: { padding: Spacing.three, gap: Spacing.three, paddingBottom: Spacing.five },
  card: { borderRadius: Radius.lg, padding: Spacing.three, gap: Spacing.three },
  heading: Type.subtitle,
  group: { gap: Spacing.one },
  label: Type.secondaryStrong,
  sportName: Type.body,
  help: Type.secondary,
  error: Type.secondaryStrong,
  actions: { gap: Spacing.two },
  saved: { borderRadius: Radius.md, padding: Spacing.three },
});
