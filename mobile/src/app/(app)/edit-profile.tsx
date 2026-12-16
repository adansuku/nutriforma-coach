import { useRouter } from 'expo-router';
import { useEffect, useState } from 'react';
import { ActivityIndicator, StyleSheet, Text, View } from 'react-native';
import { getProfile, updateProfile, type Profile, type ProfileInput } from '@/api/profile';
import { useAuth } from '@/auth/context';
import { OnboardingWizard } from '@/features/onboarding/wizard';
import { Brand, Type } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';

// Edit the existing profile from the Profile tab. Reuses the onboarding wizard
// prefilled with current values; saves via PUT.
export default function EditProfile() {
  const router = useRouter();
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
      router.back();
    } catch {
      setError('No pudimos guardar los cambios. Inténtalo de nuevo.');
      setSaving(false);
    }
  };

  if (loading) {
    return <View style={[styles.center, { backgroundColor: c.background }]}><ActivityIndicator color={Brand.green} /></View>;
  }

  // Map the stored profile into the wizard's string draft.
  const initial = profile
    ? {
        age: profile.age?.toString() ?? '', sex: profile.sex, weight: profile.weight?.toString() ?? '',
        height: profile.height?.toString() ?? '', goal: profile.goal, sport: profile.sport, level: profile.level,
        days_per_week: profile.days_per_week?.toString() ?? '', session_minutes: profile.session_minutes?.toString() ?? '',
        equipment: profile.equipment, body_fat_pct: profile.body_fat_pct?.toString() ?? '',
        diet_prefs: (profile.diet_prefs ?? []).join(', '), allergies: (profile.allergies ?? []).join(', '),
      }
    : undefined;

  return (
    <View style={{ flex: 1, backgroundColor: c.background }}>
      {error && <View style={styles.errorBar}><Text style={styles.errorText}>{error}</Text></View>}
      <OnboardingWizard initial={initial} submitLabel="Guardar cambios" loading={saving} onSubmit={onSubmit} />
    </View>
  );
}

const styles = StyleSheet.create({
  center: { flex: 1, alignItems: 'center', justifyContent: 'center' },
  errorBar: { paddingTop: 50, paddingHorizontal: 24, paddingBottom: 8 },
  errorText: { ...Type.secondaryStrong, color: Brand.danger },
});
