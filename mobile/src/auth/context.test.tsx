import React from 'react';
import { act, renderHook, waitFor } from '@testing-library/react-native';
import { AuthProvider, useAuth } from './context';
import * as authApi from '@/api/auth';
import { getProfile } from '@/api/profile';
import { clearToken, getToken } from '@/api/storage';
import { syncAcceptance } from '@/features/legal/legal';

jest.mock('@/api/auth', () => ({
  me: jest.fn(),
  login: jest.fn(),
  register: jest.fn(),
  logout: jest.fn(),
}));
jest.mock('@/api/profile', () => ({ getProfile: jest.fn() }));
jest.mock('@/api/storage', () => ({ getToken: jest.fn(), clearToken: jest.fn() }));
jest.mock('@/features/legal/legal', () => ({ syncAcceptance: jest.fn().mockResolvedValue(null) }));

const mockMe = authApi.me as jest.Mock;
const mockGetProfile = getProfile as jest.Mock;
const mockGetToken = getToken as jest.Mock;

const wrapper = ({ children }: { children: React.ReactNode }) => (
  <AuthProvider>{children}</AuthProvider>
);

const aUser = { id: '1', email: 'a@b.c', name: null, subscription: 'free' as const };

describe('useAuth', () => {
  beforeEach(() => jest.clearAllMocks());

  it('throws when used outside AuthProvider', () => {
    // Silence React's error boundary logging for this expected throw.
    const spy = jest.spyOn(console, 'error').mockImplementation(() => {});
    expect(() => renderHook(() => useAuth())).toThrow('useAuth must be used within AuthProvider');
    spy.mockRestore();
  });
});

describe('AuthProvider session restore', () => {
  beforeEach(() => jest.clearAllMocks());

  it('starts loading and clears it once the restore attempt finishes', async () => {
    mockGetToken.mockResolvedValue(null);
    const { result } = renderHook(() => useAuth(), { wrapper });

    expect(result.current.loading).toBe(true);
    await waitFor(() => expect(result.current.loading).toBe(false));
    expect(result.current.user).toBeNull();
    expect(mockMe).not.toHaveBeenCalled();
  });

  it('restores the user and profile flag when a token exists', async () => {
    mockGetToken.mockResolvedValue('tok');
    mockMe.mockResolvedValue(aUser);
    mockGetProfile.mockResolvedValue({ id: 'p1' });

    const { result } = renderHook(() => useAuth(), { wrapper });

    await waitFor(() => expect(result.current.loading).toBe(false));
    expect(result.current.user).toEqual(aUser);
    expect(result.current.hasProfile).toBe(true);
  });

  it('sets hasProfile=false when the user has no profile', async () => {
    mockGetToken.mockResolvedValue('tok');
    mockMe.mockResolvedValue(aUser);
    mockGetProfile.mockResolvedValue(null);

    const { result } = renderHook(() => useAuth(), { wrapper });

    await waitFor(() => expect(result.current.loading).toBe(false));
    expect(result.current.hasProfile).toBe(false);
  });

  it('leaves hasProfile null (fail-open) when the profile check errors', async () => {
    mockGetToken.mockResolvedValue('tok');
    mockMe.mockResolvedValue(aUser);
    mockGetProfile.mockRejectedValue(new Error('network'));

    const { result } = renderHook(() => useAuth(), { wrapper });

    await waitFor(() => expect(result.current.loading).toBe(false));
    expect(result.current.user).toEqual(aUser);
    expect(result.current.hasProfile).toBeNull();
  });

  it('clears the user when me() fails (stale/invalid token)', async () => {
    mockGetToken.mockResolvedValue('tok');
    mockMe.mockRejectedValue(new Error('401'));

    const { result } = renderHook(() => useAuth(), { wrapper });

    await waitFor(() => expect(result.current.loading).toBe(false));
    expect(result.current.user).toBeNull();
  });
});

describe('AuthProvider coach link (NUTRI-044)', () => {
  beforeEach(() => jest.clearAllMocks());

  const coachLink = {
    id: 'cc1',
    coach_name: 'Ana',
    organization_name: 'Ana Training',
    engine_plans: false,
    since: '2026-12-01T10:00:00Z',
  };

  it('signUp forwards the invitation code to register', async () => {
    mockGetToken.mockResolvedValue(null);
    (authApi.register as jest.Mock).mockResolvedValue({ ...aUser, coach: coachLink });
    const { result } = renderHook(() => useAuth(), { wrapper });
    await waitFor(() => expect(result.current.loading).toBe(false));

    await act(() => result.current.signUp('a@b.c', 'pw', 'Ada', 'K7PX9QAM'));

    expect(authApi.register).toHaveBeenCalledWith('a@b.c', 'pw', 'Ada', 'K7PX9QAM');
    expect(result.current.user?.coach).toEqual(coachLink);
    expect(result.current.hasProfile).toBe(false);
  });

  it('refreshUser re-reads the user from /users/me', async () => {
    mockGetToken.mockResolvedValue('tok');
    mockMe.mockResolvedValueOnce(aUser).mockResolvedValueOnce({ ...aUser, coach: coachLink });
    mockGetProfile.mockResolvedValue({ id: 'p1' });
    const { result } = renderHook(() => useAuth(), { wrapper });
    await waitFor(() => expect(result.current.loading).toBe(false));
    expect(result.current.user?.coach).toBeUndefined();

    await act(() => result.current.refreshUser());

    expect(result.current.user?.coach).toEqual(coachLink);
  });

  it('signOut ends the local session even when the server call fails', async () => {
    mockGetToken.mockResolvedValue('tok');
    mockMe.mockResolvedValue(aUser);
    mockGetProfile.mockResolvedValue({ id: 'p1' });
    (authApi.logout as jest.Mock).mockRejectedValue(new Error('offline'));
    const { result } = renderHook(() => useAuth(), { wrapper });
    await waitFor(() => expect(result.current.user).toEqual(aUser));

    await act(async () => {
      await expect(result.current.signOut()).rejects.toThrow('offline');
    });

    expect(result.current.user).toBeNull();
    expect(result.current.hasProfile).toBeNull();
  });
});

describe('AuthProvider disclaimer sync (NUTRI-034)', () => {
  beforeEach(() => jest.clearAllMocks());

  it('adopts the user returned by the sync after restoring the session', async () => {
    mockGetToken.mockResolvedValue('tok');
    mockMe.mockResolvedValue(aUser);
    mockGetProfile.mockResolvedValue({ id: 'p1' });
    const synced = { ...aUser, disclaimer_accepted_at: '2026-12-18T10:00:00Z' };
    (syncAcceptance as jest.Mock).mockResolvedValueOnce(synced);

    const { result } = renderHook(() => useAuth(), { wrapper });

    await waitFor(() => expect(result.current.user).toEqual(synced));
    expect(syncAcceptance).toHaveBeenCalledWith(aUser);
  });

  it('syncs after sign-in too', async () => {
    mockGetToken.mockResolvedValue(null);
    (authApi.login as jest.Mock).mockResolvedValue(aUser);
    mockGetProfile.mockResolvedValue({ id: 'p1' });
    const { result } = renderHook(() => useAuth(), { wrapper });
    await waitFor(() => expect(result.current.loading).toBe(false));

    await act(() => result.current.signIn('a@b.c', 'pw'));

    expect(syncAcceptance).toHaveBeenCalledWith(aUser);
    expect(result.current.user).toEqual(aUser);
  });
});

describe('AuthProvider endSession (NUTRI-033)', () => {
  beforeEach(() => jest.clearAllMocks());

  it.each([
    ['clears the token and the user without calling the server', () => Promise.resolve()],
    ['still signs out when the token cannot be cleared', () => Promise.reject(new Error('keychain'))],
  ])('%s', async (_name, clear) => {
    mockGetToken.mockResolvedValue('tok');
    mockMe.mockResolvedValue(aUser);
    mockGetProfile.mockResolvedValue({ id: 'p1' });
    (clearToken as jest.Mock).mockImplementationOnce(clear);
    const { result } = renderHook(() => useAuth(), { wrapper });
    await waitFor(() => expect(result.current.loading).toBe(false));
    expect(result.current.user).toEqual(aUser);

    await act(() => result.current.endSession());

    expect(clearToken).toHaveBeenCalledTimes(1);
    expect(authApi.logout).not.toHaveBeenCalled();
    expect(result.current.user).toBeNull();
    expect(result.current.hasProfile).toBeNull();
  });
});
