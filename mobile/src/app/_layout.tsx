import { Stack } from 'expo-router';
import { AuthProvider } from '@/auth/context';

// Root layout: wraps the app in the auth provider. The (app) group is
// protected; the login screen is public. Redirection lives in each group's
// layout based on session state.
export default function RootLayout() {
  return (
    <AuthProvider>
      <Stack screenOptions={{ headerShown: false }}>
        <Stack.Screen name="login" />
        <Stack.Screen name="onboarding" />
        <Stack.Screen name="(app)" />
      </Stack>
    </AuthProvider>
  );
}
