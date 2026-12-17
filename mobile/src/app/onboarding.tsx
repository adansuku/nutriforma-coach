import { Redirect, useRouter } from 'expo-router';
import { useState } from 'react';
import { StyleSheet, Text, View } from 'react-native';
import type { ProfileInput } from '@/api/profile';
import { createProfile } from '@/api/profile';
import { ApiError } from '@/api/client';
import { generateNutritionPlan, generateTrainingPlan } from '@/api/plans';
import { useAuth } from '@/auth/context';
import { TextButton } from '@/components/ui/text-button';
import { Brand, Type } from '@/constants/theme';
import { isCoachManaged } from '@/features/coach/invitation';
import { OnboardingWizard } from '@/features/onboarding/wizard';
import { t } from '@/i18n';
import { useColors } from '@/hooks/use-colors';

// New-user onboarding: creates the profile, then auto-generates the plans and
// lands on Plan. Reachable only from the entry gate (no profile yet).
// A client whose coach prepares the plans (NUTRI-044) skips the generation:
// the engine would refuse it (409) and the plan screen shows the waiting state.
// A coach account never fills the athlete profile (NUTRI-074).
export default function Onboarding() {
  const router = useRouter();
  const c = useColors();
  const { user, refreshProfile, signOut } = useAuth();
  const coachManaged = isCoachManaged(user);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);

  if (user?.role === 'coach') return <Redirect href="/coach-web" />;

  // The way out for whoever signed in with the wrong account (NUTRI-106).
  const leave = async () => {
    // The token is cleared even when the server call fails.
    await signOut().catch(() => {});
    router.replace('/login');
  };

  const onSubmit = async (data: ProfileInput) => {
    setError(null);
    setLoading(true);
    try {
      await createProfile(data);
    } catch (e) {
      // A 422 carries the backend's translated reason (e.g. an unknown diet value).
      setError(e instanceof ApiError && e.status === 422 ? e.message : t('onboarding.saveError'));
      setLoading(false);
      return;
    }

    let unfilled = false;
    if (!coachManaged) {
      // Auto-generate the first plans so the user lands on a ready plan. The
      // profile is already saved: a failure here (including a 409 from a
      // coach-managed account) lands on Plan, which offers the right state.
      // Settled, not all: a refused training plan must not lose the nutrition result.
      const [, nutrition] = await Promise.allSettled([generateTrainingPlan(), generateNutritionPlan()]);
      // `unfilled_meals` only comes in the generate response: hand it to Plan
      // so the notice shows on the very first plan too.
      unfilled = nutrition.status === 'fulfilled' && (nutrition.value.unfilled_meals?.length ?? 0) > 0;
    }

    // The (app) gate redirects back here while hasProfile is still false.
    await refreshProfile();
    router.replace(unfilled ? '/(app)/plan?unfilled=1' : '/(app)/plan');
  };

  return (
    <View style={{ flex: 1, backgroundColor: c.background }}>
      {error && (
        <View style={styles.errorBar}>
          <Text style={styles.errorText}>{error}</Text>
        </View>
      )}
      <OnboardingWizard
        submitLabel={coachManaged ? t('onboarding.submitCoached') : t('onboarding.submit')}
        loading={loading}
        onSubmit={onSubmit}
        headerAction={<TextButton label={t('profile.signOut')} tone="muted" disabled={loading} onPress={leave} />}
      />
    </View>
  );
}

const styles = StyleSheet.create({
  errorBar: { paddingTop: 50, paddingHorizontal: 24, paddingBottom: 8 },
  errorText: { ...Type.secondaryStrong, color: Brand.danger },
});
