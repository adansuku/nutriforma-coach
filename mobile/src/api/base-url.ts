import Constants from 'expo-constants';
import { Platform } from 'react-native';

const PORT = 5002;
const LOCALHOST = `http://localhost:${PORT}`;

export type ResolveInputs = {
  env?: string; // EXPO_PUBLIC_API_BASE
  platform: typeof Platform.OS;
  hostUri?: string; // Constants.expoConfig?.hostUri, e.g. "192.168.1.5:8081"
  isDev?: boolean;
};

// Pure resolver — no Expo/RN runtime access, so it's unit-testable.
// Order: explicit env → platform detection → localhost fallback.
export function resolveApiBase({ env, platform, hostUri, isDev = true }: ResolveInputs): string {
  // 1. Explicit override always wins.
  if (env) return env;

  // 2. Web always reaches the host via localhost.
  if (platform === 'web') return LOCALHOST;

  // 3. On native, prefer Expo's hostUri (Metro's LAN IP) — it's the reliable
  //    signal of "a device served by Metro", covering both a physical device
  //    and a simulator/emulator connected to the dev server. Strip Metro's
  //    port and force the backend port. The Android emulator is the exception:
  //    it must use 10.0.2.2, not the LAN IP.
  if (platform === 'android') return `http://10.0.2.2:${PORT}`;

  const host = hostUri?.split(':')[0];
  if (host) return `http://${host}:${PORT}`;

  // 4. Fallback (iOS simulator without hostUri, or unknown).
  if (isDev) {
    // eslint-disable-next-line no-console
    console.warn('[api] Could not resolve backend host; falling back to localhost. Set EXPO_PUBLIC_API_BASE to override.');
  }
  return LOCALHOST;
}

// Real resolution using Expo/RN values.
export const API_BASE = resolveApiBase({
  env: process.env.EXPO_PUBLIC_API_BASE,
  platform: Platform.OS,
  hostUri: Constants.expoConfig?.hostUri,
  isDev: __DEV__,
});
