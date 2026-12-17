import { Redirect } from 'expo-router';
import { ActivityIndicator, View } from 'react-native';
import { useAuth } from '@/auth/context';
import { Brand } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';

// Entry gate:
//  - no session        → welcome
//  - coach account     → web-panel notice (the app is athlete-only, NUTRI-074)
//  - session, no profile → onboarding
//  - session + profile (or unknown, fail-open) → the app
export default function Index() {
  const c = useColors();
  const { user, hasProfile, loading } = useAuth();

  if (loading) {
    return (
      <View style={{ flex: 1, alignItems: 'center', justifyContent: 'center', backgroundColor: c.background }}>
        <ActivityIndicator color={Brand.green} />
      </View>
    );
  }

  if (!user) return <Redirect href="/welcome" />;
  if (user.role === 'coach') return <Redirect href="/coach-web" />;
  if (hasProfile === false) return <Redirect href="/onboarding" />;
  return <Redirect href="/(app)/plan" />;
}
