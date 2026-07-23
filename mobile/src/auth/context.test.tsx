import React from 'react';
import { renderHook, waitFor } from '@testing-library/react-native';
import { AuthProvider, useAuth } from './context';
import * as authApi from '@/api/auth';
import { getProfile } from '@/api/profile';
import { getToken } from '@/api/storage';

jest.mock('@/api/auth', () => ({
  me: jest.fn(),
  login: jest.fn(),
  register: jest.fn(),
  logout: jest.fn(),
}));
jest.mock('@/api/profile', () => ({ getProfile: jest.fn() }));
jest.mock('@/api/storage', () => ({ getToken: jest.fn() }));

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
