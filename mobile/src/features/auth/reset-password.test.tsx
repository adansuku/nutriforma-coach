import { TextInput } from 'react-native';
import { act, fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import ResetPassword from '@/app/reset-password';
import { resetPassword } from '@/api/auth';
import { ApiError } from '@/api/client';
import { t } from '@/i18n';

const mockReplace = jest.fn();
const mockDismissTo = jest.fn();
const mockEndSession = jest.fn();
let mockParams: Record<string, string | string[]> = {};

jest.mock('expo-router', () => ({
  useRouter: () => ({ replace: mockReplace, dismissTo: mockDismissTo }),
  useLocalSearchParams: () => mockParams,
}));
jest.mock('@/auth/context', () => ({ useAuth: () => ({ endSession: mockEndSession }) }));
jest.mock('@/api/auth', () => ({ resetPassword: jest.fn() }));

const mockReset = resetPassword as jest.Mock;
const password = () => screen.getByLabelText('Nueva contraseña');
const repeat = () => screen.getByLabelText('Repite la contraseña');
const save = () => fireEvent.press(screen.getByRole('button', { name: 'Guardar contraseña' }));

function fill(first: string, second = first) {
  fireEvent.changeText(password(), first);
  fireEvent.changeText(repeat(), second);
}

describe('reset-password screen (NUTRI-033)', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockParams = { token: 'raw-token' };
    mockReset.mockReset().mockResolvedValue(undefined);
    mockEndSession.mockResolvedValue(undefined);
  });

  it('saves the password, closes the local session and offers to sign in', async () => {
    render(<ResetPassword />);
    fill('secret123');
    save();

    expect(await screen.findByText('Contraseña cambiada')).toBeOnTheScreen();
    expect(mockReset).toHaveBeenCalledWith('raw-token', 'secret123');
    expect(mockEndSession).toHaveBeenCalledTimes(1);
    expect(screen.queryByLabelText('Nueva contraseña')).toBeNull();

    fireEvent.press(screen.getByRole('button', { name: 'Entrar' }));
    expect(mockDismissTo).toHaveBeenCalledWith('/login');
  });

  it('moves to the second field with Enter, submits from it and ignores a second submit', async () => {
    const focus = jest.spyOn((TextInput as unknown as { prototype: { focus: () => void } }).prototype, 'focus');
    let finish: () => void = () => {};
    mockReset.mockReturnValue(new Promise<void>((resolve) => { finish = resolve; }));
    render(<ResetPassword />);
    fill('secret123');

    fireEvent(password(), 'submitEditing');
    expect(focus).toHaveBeenCalledTimes(1);
    expect(mockReset).not.toHaveBeenCalled();

    fireEvent(repeat(), 'submitEditing');
    fireEvent(repeat(), 'submitEditing');
    expect(mockReset).toHaveBeenCalledTimes(1);
    await act(async () => finish());
    expect(screen.getByText('Contraseña cambiada')).toBeOnTheScreen();
  });

  it('always offers going back to sign in, before any error (A20)', () => {
    render(<ResetPassword />);

    fireEvent.press(screen.getByRole('button', { name: 'Volver a iniciar sesión' }));

    expect(mockDismissTo).toHaveBeenCalledWith('/login');
    expect(mockReset).not.toHaveBeenCalled();
  });

  it('offers going back to sign in when the link has no token', () => {
    mockParams = {};
    render(<ResetPassword />);

    fireEvent.press(screen.getByRole('button', { name: 'Volver a iniciar sesión' }));

    expect(mockDismissTo).toHaveBeenCalledWith('/login');
  });

  it('lets password managers suggest and store the new password', () => {
    render(<ResetPassword />);
    for (const field of [password(), repeat()]) {
      expect(field.props.secureTextEntry).toBe(true);
      expect(field.props.autoComplete).toBe('new-password');
    }
  });

  it('rejects a short password without calling the server', () => {
    render(<ResetPassword />);
    fill('12345');
    save();

    expect(screen.getByText('La contraseña debe tener al menos 6 caracteres.')).toBeOnTheScreen();
    expect(mockReset).not.toHaveBeenCalled();
  });

  it('accepts exactly 6 characters', async () => {
    render(<ResetPassword />);
    fill('123456');
    save();
    await waitFor(() => expect(mockReset).toHaveBeenCalledWith('raw-token', '123456'));
    expect(await screen.findByText('Contraseña cambiada')).toBeOnTheScreen();
  });

  it('rejects two different passwords until they match', () => {
    render(<ResetPassword />);
    fill('secret123', 'secret124');
    save();

    expect(screen.getByText('Las contraseñas no coinciden.')).toBeOnTheScreen();
    expect(mockReset).not.toHaveBeenCalled();

    fireEvent.changeText(repeat(), 'secret123');
    expect(screen.queryByText('Las contraseñas no coinciden.')).toBeNull();
  });

  it('shows the 422 message, keeps the session and offers a new link', async () => {
    mockReset.mockRejectedValue(new ApiError(422, 'El enlace no es válido o ha caducado.'));
    render(<ResetPassword />);
    expect(screen.queryByRole('button', { name: 'Pedir un enlace nuevo' })).toBeNull();
    fill('secret123');
    save();

    expect(await screen.findByText('El enlace no es válido o ha caducado.')).toBeOnTheScreen();
    expect(mockEndSession).not.toHaveBeenCalled();
    fireEvent.press(screen.getByRole('button', { name: 'Pedir un enlace nuevo' }));
    expect(mockReplace).toHaveBeenCalledWith('/forgot-password');
  });

  it('does not blame the link for a server failure', async () => {
    mockReset.mockRejectedValue(new ApiError(500, 'Error de red'));
    render(<ResetPassword />);
    fill('secret123');
    save();

    expect(await screen.findByText('Error de red')).toBeOnTheScreen();
    expect(screen.queryByRole('button', { name: 'Pedir un enlace nuevo' })).toBeNull();
    expect(mockEndSession).not.toHaveBeenCalled();
  });

  it('shows the connection error and can be retried', async () => {
    mockReset.mockRejectedValueOnce(new ApiError(0, t('common.offlineError'), 'offline'));
    render(<ResetPassword />);
    fill('secret123');
    save();

    expect(await screen.findByText('No hay conexión. Comprueba tu conexión a internet e inténtalo de nuevo.')).toBeOnTheScreen();
    expect(screen.queryByRole('button', { name: 'Pedir un enlace nuevo' })).toBeNull();

    save();
    expect(await screen.findByText('Contraseña cambiada')).toBeOnTheScreen();
  });

  it.each<[string, Record<string, string | string[]>]>([
    ['no token', {}],
    ['an empty token', { token: '' }],
    ['an empty list', { token: [] }],
  ])('explains a link with %s and leads to ask for another', (_case, params) => {
    mockParams = params;
    render(<ResetPassword />);

    expect(screen.getByText('A este enlace le falta información')).toBeOnTheScreen();
    expect(screen.queryByLabelText('Nueva contraseña')).toBeNull();
    fireEvent.press(screen.getByRole('button', { name: 'Pedir un enlace nuevo' }));
    expect(mockReplace).toHaveBeenCalledWith('/forgot-password');
  });

  it('uses the first value of a repeated token', async () => {
    mockParams = { token: ['first', 'second'] };
    render(<ResetPassword />);
    fill('secret123');
    save();

    await waitFor(() => expect(mockReset).toHaveBeenCalledWith('first', 'secret123'));
    expect(await screen.findByText('Contraseña cambiada')).toBeOnTheScreen();
  });

  it('starts over when a newer link opens on the mounted screen', async () => {
    const { rerender } = render(<ResetPassword />);
    fill('secret123');
    save();
    await screen.findByText('Contraseña cambiada');

    mockParams = { token: 'newer' };
    rerender(<ResetPassword />);

    expect(password().props.value).toBe('');
  });
});
