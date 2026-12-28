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
import { StyleSheet, View } from 'react-native';
import { AuthProvider } from '@/auth/context';
import { PageTitle } from '@/components/page-title';
import { AppMaxWidth } from '@/constants/theme';
import { useColors } from '@/hooks/use-colors';

// Fonts are loaded at runtime (works in Expo Go and on web); the expo-font
// config plugin would need a prebuild. Keep the splash up until they are
// ready, and never block the app if loading fails.
SplashScreen.preventAutoHideAsync().catch(() => {});

// Root layout: wraps the app in the auth provider. The (app) group is
// protected; the login and password screens and the join/[code] invitation link are public.
// Redirection lives in the group's layout (and in coach-web) based on session state.
export default function RootLayout() {
  const [fontsLoaded, fontError] = useFonts({
    Barlow_400Regular,
    Barlow_500Medium,
    Barlow_600SemiBold,
    Barlow_700Bold,
    BarlowCondensed_700Bold,
  });

  const c = useColors();

  useEffect(() => {
    if (fontsLoaded || fontError) {
      SplashScreen.hideAsync();
    }
  }, [fontsLoaded, fontError]);

  // PageTitle stays outside the font gate: the static web export renders with the
  // fonts still pending and its HTML must already carry the title.
  return (
    <>
      <PageTitle />
      {/* One width cap for every screen; the sides share the screen background. */}
      <View style={[styles.page, { backgroundColor: c.background }]}>
        <View style={styles.column}>
          {fontsLoaded || fontError ? (
            <AuthProvider>
              <Stack screenOptions={{ headerShown: false }}>
                <Stack.Screen name="welcome" />
                <Stack.Screen name="login" />
                {/* Password recovery (NUTRI-033). Public: reset-password is the link of the email
                    (web /reset-password?token=..., nutriforma://reset-password?token=...). */}
                <Stack.Screen name="forgot-password" />
                <Stack.Screen name="reset-password" />
                <Stack.Screen name="onboarding" />
                {/* Client invitation deep link (nutriforma://join/<code>, web /join/<code>).
                    Public on purpose: it must work logged out. */}
                <Stack.Screen name="join/[code]" />
                <Stack.Screen name="(app)" />
                {/* Coach accounts (NUTRI-074): the app is athlete-only, this points to the web /admin. */}
                <Stack.Screen name="coach-web" />
              </Stack>
            </AuthProvider>
          ) : null}
        </View>
      </View>
    </>
  );
}

const styles = StyleSheet.create({
  page: { flex: 1 },
  column: { flex: 1, width: '100%', maxWidth: AppMaxWidth, alignSelf: 'center' },
});
