import React from 'react';
import { fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import EditProfile from '@/app/(app)/edit-profile';
import * as profileApi from '@/api/profile';
import { ApiError } from '@/api/client';

const mockBack = jest.fn();
const mockReplace = jest.fn();
let mockCanGoBack = true;
const mockRefreshProfile = jest.fn();
let mockWizardInitial: unknown;

jest.mock('expo-router', () => ({ useRouter: () => ({ back: mockBack, replace: mockReplace, canGoBack: () => mockCanGoBack }) }));
jest.mock('@/auth/context', () => ({ useAuth: () => ({ refreshProfile: mockRefreshProfile }) }));
jest.mock('@/api/profile');
// The wizard has its own tests; here it only records its prefill and submits.
jest.mock('@/features/onboarding/wizard', () => {
  const { Pressable, Text } = jest.requireActual('react-native');
  return {
    OnboardingWizard: ({
      initial,
      submitLabel,
      onSubmit,
    }: {
      initial: unknown;
      submitLabel: string;
      onSubmit: (d: unknown) => void;
    }) => {
      mockWizardInitial = initial;
      return (
        <Pressable onPress={() => onSubmit({ diet_prefs: [], allergies: ['gluten'] })}>
          <Text>{submitLabel}</Text>
        </Pressable>
      );
    },
  };
});

const mockGetProfile = profileApi.getProfile as jest.Mock;
const mockUpdateProfile = profileApi.updateProfile as jest.Mock;

const profile = {
  id: 'p1',
  user_id: 'u1',
  age: 34,
  sex: 'female',
  weight: 62,
  height: 168,
  body_fat_pct: null,
  goal: 'health',
  sport: 'road',
  level: 'advanced',
  days_per_week: 3,
  session_minutes: 60,
  equipment: 'gym',
  // `pescetarian` and `kiwi` are not closed values: they cannot show as chips.
  diet_prefs: ['vegan', 'pescetarian'],
  allergies: ['kiwi', 'frutos_secos', 'gluten'],
};

describe('Edit profile screen', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockCanGoBack = true;
    mockWizardInitial = undefined;
    mockGetProfile.mockResolvedValue(profile);
    mockUpdateProfile.mockResolvedValue(profile);
    mockRefreshProfile.mockResolvedValue(undefined);
  });

  it('prefills the wizard with the known diet and allergy values only', async () => {
    render(<EditProfile />);

    expect(await screen.findByText('Guardar cambios')).toBeOnTheScreen();
    expect(mockWizardInitial).toEqual({
      age: '34',
      sex: 'female',
      weight: '62',
      height: '168',
      goal: 'health',
      sport: 'road',
      level: 'advanced',
      days_per_week: '3',
      session_minutes: '60',
      equipment: 'gym',
      body_fat_pct: '',
      diet_prefs: ['vegan'],
      allergies: ['frutos_secos', 'gluten'],
    });
  });

  it('prefills empty arrays when the profile has no diet or allergies', async () => {
    mockGetProfile.mockResolvedValue({ ...profile, diet_prefs: [], allergies: [] });

    render(<EditProfile />);

    await screen.findByText('Guardar cambios');
    expect(mockWizardInitial).toEqual(expect.objectContaining({ diet_prefs: [], allergies: [] }));
  });

  it('saves the profile and goes back', async () => {
    render(<EditProfile />);
    fireEvent.press(await screen.findByText('Guardar cambios'));

    await waitFor(() => expect(mockBack).toHaveBeenCalled());
    expect(mockUpdateProfile).toHaveBeenCalledWith({ diet_prefs: [], allergies: ['gluten'] });
    expect(mockRefreshProfile).toHaveBeenCalled();
  });

  it('returns to Perfil after saving when opened directly (NUTRI-105)', async () => {
    mockCanGoBack = false;

    render(<EditProfile />);
    fireEvent.press(await screen.findByText('Guardar cambios'));

    await waitFor(() => expect(mockReplace).toHaveBeenCalledWith('/(app)/profile'));
    expect(mockBack).not.toHaveBeenCalled();
  });

  it('shows the backend reason of a 422 and stays', async () => {
    mockUpdateProfile.mockRejectedValue(new ApiError(422, 'Las alergias no son válidas'));

    render(<EditProfile />);
    fireEvent.press(await screen.findByText('Guardar cambios'));

    expect(await screen.findByText('Las alergias no son válidas')).toBeOnTheScreen();
    expect(screen.queryByText('No pudimos guardar los cambios. Inténtalo de nuevo.')).toBeNull();
    expect(mockBack).not.toHaveBeenCalled();
  });

  it('shows the generic error on any other failure', async () => {
    mockUpdateProfile.mockRejectedValue(new Error('network'));

    render(<EditProfile />);
    fireEvent.press(await screen.findByText('Guardar cambios'));

    expect(await screen.findByText('No pudimos guardar los cambios. Inténtalo de nuevo.')).toBeOnTheScreen();
    expect(mockBack).not.toHaveBeenCalled();
  });

  it('has a header whose back arrow leaves without saving (NUTRI-105)', async () => {
    mockGetProfile.mockResolvedValue(profile);

    render(<EditProfile />);

    expect(await screen.findByRole('header', { name: 'Editar perfil' })).toBeOnTheScreen();
    fireEvent.press(screen.getByRole('button', { name: 'Atrás' }));
    expect(mockBack).toHaveBeenCalled();
    expect(mockUpdateProfile).not.toHaveBeenCalled();
  });
});
