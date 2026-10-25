import { useRouter } from 'expo-router';
import { useState } from 'react';
import { StyleSheet, Text, View } from 'react-native';
import type { ProfileInput } from '@/api/profile';
import { createProfile } from '@/api/profile';
import { generateNutritionPlan, generateTrainingPlan } from '@/api/plans';
import { Brand, Type } from '@/constants/theme';
import { OnboardingWizard } from '@/features/onboarding/wizard';
import { useColors } from '@/hooks/use-colors';

// New-user onboarding: creates the profile, then auto-generates the plans and
// lands on Plan. Reachable only from the entry gate (no profile yet).
export default function Onboarding() {
  const router = useRouter();
  const c = useColors();
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const onSubmit = async (data: ProfileInput) => {
    setError(null);
    setLoading(true);
    try {
      await createProfile(data);
      // Auto-generate the first plans so the user lands on a ready plan.
      await Promise.all([generateTrainingPlan(), generateNutritionPlan()]);
      router.replace('/(app)/plan');
    } catch {
      setError('No pudimos guardar tu perfil. Revisa los datos e inténtalo de nuevo.');
      setLoading(false);
    }
  };

  return (
    <View style={{ flex: 1, backgroundColor: c.background }}>
      {error && (
        <View style={styles.errorBar}>
          <Text style={styles.errorText}>{error}</Text>
        </View>
      )}
      <OnboardingWizard submitLabel="Crear mi plan" loading={loading} onSubmit={onSubmit} />
    </View>
  );
}

const styles = StyleSheet.create({
  errorBar: { paddingTop: 50, paddingHorizontal: 24, paddingBottom: 8 },
  errorText: { ...Type.secondaryStrong, color: Brand.danger },
});
