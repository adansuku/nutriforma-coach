import { act, fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import { StyleSheet } from 'react-native';
import PrivacyScreen from '@/app/(app)/privacy';
import * as accountApi from '@/api/account';
import { ApiError } from '@/api/client';
import { Colors } from '@/constants/theme';
import * as shareExport from '@/features/privacy/share-export';

const mockReplace = jest.fn();
const mockSignOut = jest.fn().mockResolvedValue(undefined);

jest.mock('expo-router', () => ({
  useRouter: () => ({ back: jest.fn(), replace: mockReplace, canGoBack: () => true }),
}));
jest.mock('@/auth/context', () => ({ useAuth: () => ({ user: { id: 'u1' }, signOut: mockSignOut }) }));
jest.mock('@/api/account');
jest.mock('@/features/privacy/share-export');
jest.mock('@/features/legal/legal', () => ({ clearAcceptance: jest.fn().mockResolvedValue(undefined) }));

describe('Privacy and data screen', () => {
  beforeEach(() => jest.clearAllMocks());

  it('exports the data and hands it to the share step', async () => {
    (accountApi.exportAccountData as jest.Mock).mockResolvedValue({ user: { id: 'u1' } });
    render(<PrivacyScreen />);

    fireEvent.press(screen.getByRole('button', { name: 'Descargar mis datos' }));

    await waitFor(() => expect(shareExport.shareExport).toHaveBeenCalledWith({ user: { id: 'u1' } }, 'Mis datos de Nutriforma'));
  });

  it('shows an error when the export fails', async () => {
    (accountApi.exportAccountData as jest.Mock).mockRejectedValue(new Error('x'));
    render(<PrivacyScreen />);

    fireEvent.press(screen.getByRole('button', { name: 'Descargar mis datos' }));

    expect(await screen.findByText(/No pudimos preparar la descarga/)).toBeOnTheScreen();
  });

  it('asks for the password before deleting and cannot be confirmed empty', () => {
    render(<PrivacyScreen />);
    fireEvent.press(screen.getByRole('button', { name: 'Eliminar mi cuenta' }));

    expect(screen.getByText(/no se puede deshacer/)).toBeOnTheScreen();
    // The shared ConfirmBlock with its danger button (A55).
    const confirm = screen.getByRole('button', { name: 'Sí, eliminar para siempre' });
    expect(StyleSheet.flatten(confirm.props.style).backgroundColor).toBe(Colors.light.danger);

    fireEvent.press(confirm);

    expect(screen.getByText('Escribe tu contraseña para confirmar.')).toBeOnTheScreen();
    expect(accountApi.deleteAccount).not.toHaveBeenCalled();
  });

  it('deletes, ends the session and goes to welcome', async () => {
    (accountApi.deleteAccount as jest.Mock).mockResolvedValue(undefined);
    render(<PrivacyScreen />);
    fireEvent.press(screen.getByRole('button', { name: 'Eliminar mi cuenta' }));
    fireEvent.changeText(screen.getByLabelText('Contraseña'), 'secret');

    await act(async () => {
      fireEvent.press(screen.getByRole('button', { name: 'Sí, eliminar para siempre' }));
    });

    expect(accountApi.deleteAccount).toHaveBeenCalledWith('secret');
    expect(shareExport.clearExports).toHaveBeenCalled();
    expect(mockSignOut).toHaveBeenCalled();
    expect(mockReplace).toHaveBeenCalledWith('/welcome');
  });

  it('shows the backend refusal and keeps the session', async () => {
    (accountApi.deleteAccount as jest.Mock).mockRejectedValue(new ApiError(422, 'Eres el último propietario'));
    render(<PrivacyScreen />);
    fireEvent.press(screen.getByRole('button', { name: 'Eliminar mi cuenta' }));
    fireEvent.changeText(screen.getByLabelText('Contraseña'), 'secret');

    fireEvent.press(screen.getByRole('button', { name: 'Sí, eliminar para siempre' }));

    expect(await screen.findByText('Eres el último propietario')).toBeOnTheScreen();
    expect(mockSignOut).not.toHaveBeenCalled();
    expect(mockReplace).not.toHaveBeenCalled();
  });

  it('keeps the warning and «Cancelar» readable on the surface card (A56)', () => {
    render(<PrivacyScreen />);
    fireEvent.press(screen.getByRole('button', { name: 'Eliminar mi cuenta' }));

    // AA text, never the 4.2:1 `danger` fill colour; the entry row uses dangerText.
    const warning = StyleSheet.flatten(screen.getByText(/no se puede deshacer/).props.style);
    expect(warning.color).not.toBe(Colors.light.danger);
    expect([Colors.light.inkMuted, Colors.light.dangerText, Colors.light.ink]).toContain(warning.color);
    expect(screen.getByText('Eliminar mi cuenta')).toHaveStyle({ color: Colors.light.dangerText });
    // Tertiary on the surface card keeps its pill: the background fill.
    const cancel = screen.getByRole('button', { name: 'Cancelar' });
    expect(StyleSheet.flatten(cancel.props.style).backgroundColor).toBe(Colors.light.background);
  });

  it('cancels the confirmation', () => {
    render(<PrivacyScreen />);
    fireEvent.press(screen.getByRole('button', { name: 'Eliminar mi cuenta' }));
    fireEvent.press(screen.getByRole('button', { name: 'Cancelar' }));

    expect(screen.queryByLabelText('Contraseña')).toBeNull();
  });
});
