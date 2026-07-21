import * as SecureStore from 'expo-secure-store';
import { Platform } from 'react-native';

// Token storage: SecureStore on native, localStorage on web (SecureStore is
// a no-op there). Small wrapper so the rest of the app doesn't branch.
const KEY = 'nutriforma.jwt';

export async function saveToken(token: string): Promise<void> {
  if (Platform.OS === 'web') {
    localStorage.setItem(KEY, token);
  } else {
    await SecureStore.setItemAsync(KEY, token);
  }
}

export async function getToken(): Promise<string | null> {
  if (Platform.OS === 'web') {
    return localStorage.getItem(KEY);
  }
  return SecureStore.getItemAsync(KEY);
}

export async function clearToken(): Promise<void> {
  if (Platform.OS === 'web') {
    localStorage.removeItem(KEY);
  } else {
    await SecureStore.deleteItemAsync(KEY);
  }
}
