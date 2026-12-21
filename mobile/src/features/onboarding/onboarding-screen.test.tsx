import React from 'react';
import { fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import Onboarding from '@/app/onboarding';
import * as plansApi from '@/api/plans';
import * as profileApi from '@/api/profile';
import { ApiError } from '@/api/client';
import * as legal from '@/features/legal/legal';

const mockReplace = jest.fn();
const mockRefreshProfile = jest.fn();
const mockSignOut = jest.fn();
let mockUser: Record<string, unknown> | null = null;
let mockSessionLoading = false;

jest.mock('expo-router', () => {
  const { Text } = jest.requireActual('react-native');
  return {
    useRouter: () => ({ replace: mockReplace }),
    Redirect: ({ href }: { href: string }) => <Text>{`redirect:${href}`}</Text>,
  };
});
jest.mock('@/auth/context', () => ({
  useAuth: () => ({ user: mockUser, loading: mockSessionLoading, refreshProfile: mockRefreshProfile, signOut: mockSignOut }),
}));
jest.mock('@/features/legal/legal', () => ({
  ...jest.requireActual('@/features/legal/legal'),
  loadAcceptance: jest.fn(),
  saveAcceptance: jest.fn(),
}));
jest.mock('@/api/plans');
jest.mock('@/api/profile');
// The wizard has its own tests; here it only needs to submit.
jest.mock('@/features/onboarding/wizard', () => {
  const { Pressable, Text, View } = jest.requireActual('react-native');
  return {
    OnboardingWizard: ({
      submitLabel,
      onSubmit,
      headerAction,
      error,
    }: {
      submitLabel: string;
      onSubmit: (d: unknown) => void;
      headerAction?: React.ReactNode;
      error?: string | null;
    }) => (
      <View>
        {headerAction}
        {error ? <Text testID="wizard-error">{error}</Text> : null}
        <Pressable onPress={() => onSubmit({ age: 30 })}>
          <Text>{submitLabel}</Text>
        </Pressable>
      </View>
    ),
  };
});

const mockCreateProfile = profileApi.createProfile as jest.Mock;
const mockGenerateTraining = plansApi.generateTrainingPlan as jest.Mock;
const mockGenerateNutrition = plansApi.generateNutritionPlan as jest.Mock;

const mockLoadAcceptance = legal.loadAcceptance as jest.Mock;
const mockSaveAcceptance = legal.saveAcceptance as jest.Mock;

const coach = { id: 'cc1', coach_name: 'Ana', organization_name: 'Ana Training', since: null };

describe('Onboarding screen', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockUser = { id: 'u1', email: 'a@b.c' };
    mockSessionLoading = false;
    mockCreateProfile.mockResolvedValue({ id: 'p1' });
    mockGenerateTraining.mockResolvedValue({ id: 't1' });
    mockGenerateNutrition.mockResolvedValue({ id: 'n1' });
    mockRefreshProfile.mockResolvedValue(undefined);
    mockLoadAcceptance.mockResolvedValue({ version: 1, accepted_at: '2026-12-18T10:00:00Z' });
    mockSaveAcceptance.mockResolvedValue({ version: 1, accepted_at: '2026-12-18T10:00:00Z' });
  });

  describe('medical disclaimer (NUTRI-035)', () => {
    beforeEach(() => mockLoadAcceptance.mockResolvedValue(null));

    it('shows the disclaimer before the wizard and needs both confirmations', async () => {
      render(<Onboarding />);

      expect(await screen.findByText(/No apta para personas con trastornos de la conducta alimentaria/)).toBeOnTheScreen();
      expect(screen.queryByText('Crear mi plan')).toBeNull();
      expect(screen.getByRole('button', { name: 'Continuar' })).toBeDisabled();

      fireEvent.press(screen.getByRole('checkbox', { name: 'He leído y entiendo este aviso.' }));
      expect(screen.getByRole('button', { name: 'Continuar' })).toBeDisabled();

      fireEvent.press(screen.getByRole('checkbox', { name: /no tengo un trastorno de la conducta alimentaria/ }));
      fireEvent.press(screen.getByRole('button', { name: 'Continuar' }));

      expect(await screen.findByText('Crear mi plan')).toBeOnTheScreen();
      expect(mockSaveAcceptance).toHaveBeenCalledWith('u1');
    });

    it('goes on to the wizard when the acceptance cannot be stored', async () => {
      mockSaveAcceptance.mockRejectedValue(new Error('storage full'));
      render(<Onboarding />);

      fireEvent.press(await screen.findByRole('checkbox', { name: 'He leído y entiendo este aviso.' }));
      fireEvent.press(screen.getByRole('checkbox', { name: /no tengo un trastorno de la conducta alimentaria/ }));
      fireEvent.press(screen.getByRole('button', { name: 'Continuar' }));

      expect(await screen.findByText('Crear mi plan')).toBeOnTheScreen();
    });

    it('lets the user leave from the disclaimer', async () => {
      mockSignOut.mockResolvedValue(undefined);
      render(<Onboarding />);

      fireEvent.press(await screen.findByRole('button', { name: 'Cerrar sesión' }));

      await waitFor(() => expect(mockReplace).toHaveBeenCalledWith('/login'));
    });
  });

  it('sends a visitor without a session to login, once the session is read', () => {
    mockUser = null;
    mockSessionLoading = true;
    const { rerender } = render(<Onboarding />);
    expect(screen.queryByText('redirect:/login')).toBeNull();

    mockSessionLoading = false;
    rerender(<Onboarding />);
    expect(screen.getByText('redirect:/login')).toBeOnTheScreen();
  });

  it('sends a coach account to the web-panel notice, never the athlete form (NUTRI-074)', () => {
    mockUser = { id: 'u2', email: 'ana@x.com', role: 'coach' };

    render(<Onboarding />);

    expect(screen.getByText('redirect:/coach-web')).toBeOnTheScreen();
    expect(screen.queryByText('Crear mi plan')).toBeNull();
  });

  it.each([
    ['the server call works', () => mockSignOut.mockResolvedValue(undefined)],
    ['the server call fails', () => mockSignOut.mockRejectedValue(new Error('network'))],
  ])('signs out to the login when %s (NUTRI-106)', async (_case, arrange) => {
    arrange();
    render(<Onboarding />);

    fireEvent.press(await screen.findByRole('button', { name: 'Cerrar sesión' }));

    await waitFor(() => expect(mockReplace).toHaveBeenCalledWith('/login'));
    expect(mockSignOut).toHaveBeenCalled();
    expect(mockCreateProfile).not.toHaveBeenCalled();
  });

  it('cannot sign out while the profile is being saved', async () => {
    mockCreateProfile.mockReturnValue(new Promise(() => {}));
    render(<Onboarding />);

    fireEvent.press(await screen.findByText('Crear mi plan'));

    await waitFor(() => expect(screen.getByRole('button', { name: 'Cerrar sesión' })).toBeDisabled());
  });

  it('creates the profile, generates both plans and lands on Plan', async () => {
    render(<Onboarding />);
    fireEvent.press(await screen.findByText('Crear mi plan'));

    await waitFor(() => expect(mockReplace).toHaveBeenCalledWith('/(app)/plan'));
    expect(mockCreateProfile).toHaveBeenCalledWith({ age: 30 });
    expect(mockGenerateTraining).toHaveBeenCalled();
    expect(mockGenerateNutrition).toHaveBeenCalled();
    expect(mockRefreshProfile).toHaveBeenCalled();
  });

  it('tells Plan when the first nutrition plan left meals unfilled (NUTRI-067)', async () => {
    mockGenerateNutrition.mockResolvedValue({ id: 'n1', unfilled_meals: [{ day: 1, type: 'snack' }] });

    render(<Onboarding />);
    fireEvent.press(await screen.findByText('Crear mi plan'));

    await waitFor(() => expect(mockReplace).toHaveBeenCalledWith('/(app)/plan?unfilled=1'));
  });

  it('keeps the unfilled notice when the training plan is refused (NUTRI-108)', async () => {
    mockGenerateTraining.mockRejectedValue(new ApiError(422, 'Sin plan automático'));
    mockGenerateNutrition.mockResolvedValue({ id: 'n1', unfilled_meals: [{ day: 1, type: 'snack' }] });

    render(<Onboarding />);
    fireEvent.press(await screen.findByText('Crear mi plan'));

    await waitFor(() => expect(mockReplace).toHaveBeenCalledWith('/(app)/plan?unfilled=1'));
  });

  it('does not generate plans for a coach-managed client (NUTRI-044)', async () => {
    mockUser = { ...mockUser, coach: { ...coach, engine_plans: false } };

    render(<Onboarding />);
    fireEvent.press(await screen.findByText('Guardar mi perfil'));

    await waitFor(() => expect(mockReplace).toHaveBeenCalledWith('/(app)/plan'));
    expect(mockCreateProfile).toHaveBeenCalled();
    expect(mockGenerateTraining).not.toHaveBeenCalled();
    expect(mockGenerateNutrition).not.toHaveBeenCalled();
  });

  it('still generates when the coach enabled engine plans', async () => {
    mockUser = { ...mockUser, coach: { ...coach, engine_plans: true } };

    render(<Onboarding />);
    fireEvent.press(await screen.findByText('Crear mi plan'));

    await waitFor(() => expect(mockReplace).toHaveBeenCalledWith('/(app)/plan'));
    expect(mockGenerateTraining).toHaveBeenCalled();
  });

  it('a 409 from generate does not block landing on Plan', async () => {
    mockGenerateTraining.mockRejectedValue(new ApiError(409, 'Tu entrenador prepara tus planes'));

    render(<Onboarding />);
    fireEvent.press(await screen.findByText('Crear mi plan'));

    await waitFor(() => expect(mockReplace).toHaveBeenCalledWith('/(app)/plan'));
    expect(screen.queryByText('No pudimos guardar tu perfil. Revisa los datos e inténtalo de nuevo.')).toBeNull();
  });

  it('shows the generic error and stays when the profile cannot be saved', async () => {
    mockCreateProfile.mockRejectedValue(new ApiError(500, 'boom'));

    render(<Onboarding />);
    fireEvent.press(await screen.findByText('Crear mi plan'));

    expect(
      await screen.findByText('No pudimos guardar tu perfil. Revisa los datos e inténtalo de nuevo.'),
    ).toBeOnTheScreen();
    expect(mockGenerateTraining).not.toHaveBeenCalled();
    expect(mockReplace).not.toHaveBeenCalled();
  });

  it('hands the save error to the wizard, next to its button (A23)', async () => {
    mockCreateProfile.mockRejectedValue(new ApiError(500, 'boom'));

    render(<Onboarding />);
    fireEvent.press(await screen.findByText('Crear mi plan'));

    expect(await screen.findByTestId('wizard-error')).toHaveTextContent(
      'No pudimos guardar tu perfil. Revisa los datos e inténtalo de nuevo.',
    );
  });

  it('says to check the connection when the profile cannot be sent offline', async () => {
    mockCreateProfile.mockRejectedValue(new ApiError(0, 'Sin conexión. Comprueba tu conexión.', 'offline'));

    render(<Onboarding />);
    fireEvent.press(await screen.findByText('Crear mi plan'));

    expect(await screen.findByTestId('wizard-error')).toHaveTextContent('Sin conexión. Comprueba tu conexión.');
    expect(mockReplace).not.toHaveBeenCalled();
  });

  it('shows the backend reason of a 422 and stays (NUTRI-067)', async () => {
    mockCreateProfile.mockRejectedValue(new ApiError(422, 'Las alergias no son válidas'));

    render(<Onboarding />);
    fireEvent.press(await screen.findByText('Crear mi plan'));

    expect(await screen.findByText('Las alergias no son válidas')).toBeOnTheScreen();
    expect(screen.queryByText('No pudimos guardar tu perfil. Revisa los datos e inténtalo de nuevo.')).toBeNull();
    expect(mockGenerateTraining).not.toHaveBeenCalled();
    expect(mockReplace).not.toHaveBeenCalled();
  });
});
