import {
  Barlow_400Regular,
  Barlow_500Medium,
  Barlow_600SemiBold,
  Barlow_700Bold,
  useFonts,
} from '@expo-google-fonts/barlow';
import { BarlowCondensed_700Bold } from '@expo-google-fonts/barlow-condensed';
import { Stack } from 'expo-router';
import * as SplashScreen from 'expo-splash-screen';
import { useEffect } from 'react';
import { AuthProvider } from '@/auth/context';

// Fonts are loaded at runtime (works in Expo Go and on web); the expo-font
// config plugin would need a prebuild. Keep the splash up until they are
// ready, and never block the app if loading fails.
SplashScreen.preventAutoHideAsync().catch(() => {});

// Root layout: wraps the app in the auth provider. The (app) and (coach) groups are
// protected; the login screen and the join/[code] invitation link are public.
// Redirection lives in each group's layout based on session state.
export default function RootLayout() {
  const [fontsLoaded, fontError] = useFonts({
    Barlow_400Regular,
    Barlow_500Medium,
    Barlow_600SemiBold,
    Barlow_700Bold,
    BarlowCondensed_700Bold,
  });

  useEffect(() => {
    if (fontsLoaded || fontError) {
      SplashScreen.hideAsync();
    }
  }, [fontsLoaded, fontError]);

  if (!fontsLoaded && !fontError) {
    return null;
  }

  return (
    <AuthProvider>
      <Stack screenOptions={{ headerShown: false }}>
        <Stack.Screen name="welcome" />
        <Stack.Screen name="login" />
        <Stack.Screen name="onboarding" />
        {/* Client invitation deep link (nutriforma://join/<code>, web /join/<code>).
            Public on purpose: it must work logged out. */}
        <Stack.Screen name="join/[code]" />
        <Stack.Screen name="(app)" />
        {/* Coach panel (NUTRI-050): coach accounts only, under /panel. */}
        <Stack.Screen name="(coach)" />
      </Stack>
    </AuthProvider>
  );
}
