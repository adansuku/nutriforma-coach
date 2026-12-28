import { Platform } from 'react-native';
import * as SecureStore from 'expo-secure-store';
import { saveToken, getToken, clearToken, saveItem, getItem, removeItem } from './storage';

jest.mock('expo-secure-store', () => ({
  setItemAsync: jest.fn(),
  getItemAsync: jest.fn(),
  deleteItemAsync: jest.fn(),
}));

const KEY = 'nutriforma.jwt';

// Platform.OS is read-only at the type level; override it per test.
function setPlatform(os: 'web' | 'ios') {
  Object.defineProperty(Platform, 'OS', { value: os, configurable: true });
}

// The RN test environment has no DOM, so stub the bits of localStorage the
// web branch of storage.ts uses (get/set/remove).
function installLocalStorage() {
  const store = new Map<string, string>();
  const mock = {
    getItem: (k: string) => (store.has(k) ? store.get(k)! : null),
    setItem: (k: string, v: string) => void store.set(k, v),
    removeItem: (k: string) => void store.delete(k),
    clear: () => store.clear(),
  };
  Object.defineProperty(globalThis, 'localStorage', { value: mock, configurable: true });
  return store;
}

describe('storage', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    installLocalStorage();
  });

  describe('on web', () => {
    beforeEach(() => setPlatform('web'));

    it('saveToken writes to localStorage, not SecureStore', async () => {
      await saveToken('tok-1');
      expect(localStorage.getItem(KEY)).toBe('tok-1');
      expect(SecureStore.setItemAsync).not.toHaveBeenCalled();
    });

    it('getToken reads from localStorage (null when absent)', async () => {
      expect(await getToken()).toBeNull();
      localStorage.setItem(KEY, 'tok-2');
      expect(await getToken()).toBe('tok-2');
      expect(SecureStore.getItemAsync).not.toHaveBeenCalled();
    });

    it('clearToken removes from localStorage', async () => {
      localStorage.setItem(KEY, 'tok-3');
      await clearToken();
      expect(localStorage.getItem(KEY)).toBeNull();
      expect(SecureStore.deleteItemAsync).not.toHaveBeenCalled();
    });

    it('saveItem and getItem use localStorage under the given key', async () => {
      expect(await getItem('other')).toBeNull();
      await saveItem('other', 'v1');
      expect(localStorage.getItem('other')).toBe('v1');
      expect(await getItem('other')).toBe('v1');
      expect(SecureStore.setItemAsync).not.toHaveBeenCalled();
    });
  });

  describe('on native', () => {
    beforeEach(() => setPlatform('ios'));

    it('saveToken writes to SecureStore under the key', async () => {
      await saveToken('tok-4');
      expect(SecureStore.setItemAsync).toHaveBeenCalledWith(KEY, 'tok-4');
    });

    it('getToken reads from SecureStore', async () => {
      (SecureStore.getItemAsync as jest.Mock).mockResolvedValue('tok-5');
      expect(await getToken()).toBe('tok-5');
      expect(SecureStore.getItemAsync).toHaveBeenCalledWith(KEY);
    });

    it('clearToken deletes from SecureStore', async () => {
      await clearToken();
      expect(SecureStore.deleteItemAsync).toHaveBeenCalledWith(KEY);
    });

    it('saveItem and getItem use SecureStore under the given key', async () => {
      (SecureStore.getItemAsync as jest.Mock).mockResolvedValue('v2');
      await saveItem('other', 'v2');
      expect(SecureStore.setItemAsync).toHaveBeenCalledWith('other', 'v2');
      expect(await getItem('other')).toBe('v2');
      expect(SecureStore.getItemAsync).toHaveBeenCalledWith('other');
    });
  });
});

describe('removeItem', () => {
  it('removes from SecureStore on native', async () => {
    setPlatform('ios');
    await removeItem('k');
    expect(SecureStore.deleteItemAsync).toHaveBeenCalledWith('k');
  });

  it('removes from localStorage on web', async () => {
    setPlatform('web');
    const store = installLocalStorage();
    store.set('k', 'v');
    await removeItem('k');
    expect(store.has('k')).toBe(false);
  });
});
