import { useEffect, useState } from 'react';
import { ActivityIndicator, StyleSheet, Text, View } from 'react-native';
import { ApiError } from '@/api/client';
import { getProfile, updateProfile, type Profile, type ProfileInput } from '@/api/profile';
import { useAuth } from '@/auth/context';
import { ScreenHeader } from '@/components/ui/screen-header';
import { OnboardingWizard } from '@/features/onboarding/wizard';
import { ALLERGIES, DIET_PREFS, knownValues } from '@/constants/profile-options';
import { Brand, Spacing, Type } from '@/constants/theme';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';
import { useGoBack } from '@/hooks/use-go-back';

// Edit the existing profile from the Profile tab. Reuses the onboarding wizard
// prefilled with current values; saves via PUT.
export default function EditProfile() {
  const goBack = useGoBack();
  const c = useColors();
  const { refreshProfile } = useAuth();
  const [profile, setProfile] = useState<Profile | null>(null);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => { getProfile().then((p) => { setProfile(p); setLoading(false); }); }, []);

  const onSubmit = async (data: ProfileInput) => {
    setError(null);
    setSaving(true);
    try {
      await updateProfile(data);
      await refreshProfile();
      goBack();
    } catch (e) {
      // A 422 carries the backend's translated reason (e.g. an unknown diet value).
      setError(e instanceof ApiError && e.status === 422 ? e.message : t('profile.editSaveError'));
      setSaving(false);
    }
  };

  if (loading) {
    return <View style={[styles.center, { backgroundColor: c.background }]}><ActivityIndicator color={Brand.green} /></View>;
  }

  // Map the stored profile into the wizard's draft. Stored diet/allergy values
  // the closed lists do not know are dropped: they cannot show as a chip.
  const initial = profile
    ? {
        age: profile.age?.toString() ?? '', sex: profile.sex, weight: profile.weight?.toString() ?? '',
        height: profile.height?.toString() ?? '', goal: profile.goal, sport: profile.sport, level: profile.level,
        days_per_week: profile.days_per_week?.toString() ?? '', session_minutes: profile.session_minutes?.toString() ?? '',
        equipment: profile.equipment, body_fat_pct: profile.body_fat_pct?.toString() ?? '',
        diet_prefs: knownValues(profile.diet_prefs, DIET_PREFS), allergies: knownValues(profile.allergies, ALLERGIES),
      }
    : undefined;

  return (
    <View style={{ flex: 1, backgroundColor: c.background }}>
      <View style={styles.header}><ScreenHeader title={t('profile.edit')} /></View>
      {error && <View style={styles.errorBar}><Text style={styles.errorText}>{error}</Text></View>}
      <OnboardingWizard compactTop initial={initial} submitLabel={t('profile.editSubmit')} loading={saving} onSubmit={onSubmit} />
    </View>
  );
}

const styles = StyleSheet.create({
  center: { flex: 1, alignItems: 'center', justifyContent: 'center' },
  header: { paddingTop: Spacing.five, paddingHorizontal: Spacing.three },
  errorBar: { paddingHorizontal: 24, paddingBottom: 8 },
  errorText: { ...Type.secondaryStrong, color: Brand.danger },
});
