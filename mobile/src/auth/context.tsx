import { createContext, useCallback, useContext, useEffect, useMemo, useState } from 'react';
import * as authApi from '@/api/auth';
import { getProfile } from '@/api/profile';
import { clearToken, getToken } from '@/api/storage';
import { syncAcceptance } from '@/features/legal/legal';

// hasProfile: true/false once known, null while unknown (e.g. network error).
type AuthState = {
  user: authApi.User | null;
  hasProfile: boolean | null;
  loading: boolean;
  signIn: (email: string, password: string) => Promise<void>;
  signUp: (email: string, password: string, name: string, invitationCode?: string) => Promise<void>;
  signOut: () => Promise<void>;
  // Local only, never fails: for a session the server has already ended.
  endSession: () => Promise<void>;
  refreshProfile: () => Promise<void>;
  // Re-reads /users/me (e.g. after accepting or leaving a coach).
  refreshUser: () => Promise<void>;
};

const AuthContext = createContext<AuthState | null>(null);

export function AuthProvider({ children }: { children: React.ReactNode }) {
  const [user, setUser] = useState<authApi.User | null>(null);
  const [hasProfile, setHasProfile] = useState<boolean | null>(null);
  const [loading, setLoading] = useState(true);

  // Load whether the signed-in user has a profile. On network error leave it
  // null so the gate can fail-open (send to the app, not trap in onboarding).
  const loadProfileFlag = useCallback(async () => {
    try {
      setHasProfile((await getProfile()) !== null);
    } catch {
      setHasProfile(null);
    }
  }, []);

  // Brings the backend's record of the medical notice up to date with the one
  // stored on this device (NUTRI-034). Never blocks or fails the session.
  const adopt = useCallback(async (loaded: authApi.User) => {
    setUser((await syncAcceptance(loaded)) ?? loaded);
  }, []);

  useEffect(() => {
    (async () => {
      const token = await getToken();
      if (token) {
        try {
          await adopt(await authApi.me());
          await loadProfileFlag();
        } catch {
          setUser(null);
        }
      }
      setLoading(false);
    })();
  }, [loadProfileFlag, adopt]);

  const signIn = useCallback(async (email: string, password: string) => {
    await adopt(await authApi.login(email, password));
    await loadProfileFlag();
  }, [loadProfileFlag, adopt]);

  const signUp = useCallback(
    async (email: string, password: string, name: string, invitationCode?: string) => {
      setUser(await authApi.register(email, password, name, invitationCode));
      setHasProfile(false); // a brand-new user has no profile yet
    },
    [],
  );

  const refreshUser = useCallback(async () => {
    setUser(await authApi.me());
  }, []);

  // The token is cleared even when the server call fails, so the session
  // ends locally either way; the error still reaches the caller.
  const signOut = useCallback(async () => {
    try {
      await authApi.logout();
    } finally {
      setUser(null);
      setHasProfile(null);
    }
  }, []);

  const endSession = useCallback(async () => {
    try {
      await clearToken();
    } catch {
      // The server rejects the leftover token, so the next start drops it.
    }
    setUser(null);
    setHasProfile(null);
  }, []);

  const value = useMemo(
    () => ({
      user,
      hasProfile,
      loading,
      signIn,
      signUp,
      signOut,
      endSession,
      refreshProfile: loadProfileFlag,
      refreshUser,
    }),
    [user, hasProfile, loading, signIn, signUp, signOut, endSession, loadProfileFlag, refreshUser],
  );

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}

export function useAuth(): AuthState {
  const ctx = useContext(AuthContext);
  if (!ctx) throw new Error('useAuth must be used within AuthProvider');
  return ctx;
}
