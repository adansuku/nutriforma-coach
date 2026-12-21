import { act, fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import ForgotPassword from '@/app/forgot-password';
import { requestPasswordReset } from '@/api/auth';
import { ApiError } from '@/api/client';
import { t } from '@/i18n';

const mockDismissTo = jest.fn();
let mockParams: Record<string, string | string[]> = {};

jest.mock('expo-router', () => ({
  useRouter: () => ({ dismissTo: mockDismissTo }),
  useLocalSearchParams: () => mockParams,
}));
jest.mock('@/api/auth', () => ({ requestPasswordReset: jest.fn() }));

const mockRequest = requestPasswordReset as jest.Mock;
const email = () => screen.getByLabelText('Correo electrónico');
const send = () => fireEvent.press(screen.getByRole('button', { name: 'Enviar enlace' }));

describe('forgot-password screen (NUTRI-033)', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockParams = {};
    mockRequest.mockReset().mockResolvedValue(undefined);
  });

  it('starts with the email typed in login and confirms without revealing the account', async () => {
    mockParams = { email: 'ana@x.com' };
    render(<ForgotPassword />);
    expect(email().props.value).toBe('ana@x.com');

    send();

    expect(await screen.findByText(/^Si hay una cuenta con ese email/)).toBeOnTheScreen();
    expect(screen.getByText(/carpeta de spam/)).toBeOnTheScreen();
    expect(mockRequest).toHaveBeenCalledWith('ana@x.com');
    expect(screen.queryByLabelText('Correo electrónico')).toBeNull();
  });

  it('submits with Enter, trimmed, and ignores a second submit in flight', async () => {
    let finish: () => void = () => {};
    mockRequest.mockReturnValue(new Promise<void>((resolve) => { finish = resolve; }));
    render(<ForgotPassword />);
    fireEvent.changeText(email(), '  ana@x.com ');

    fireEvent(email(), 'submitEditing');
    fireEvent(email(), 'submitEditing');

    expect(mockRequest).toHaveBeenCalledTimes(1);
    expect(mockRequest).toHaveBeenCalledWith('ana@x.com');
    await act(async () => finish());
    expect(screen.getByText('Revisa tu correo')).toBeOnTheScreen();
  });

  it.each(['', '   ', 'ana', 'ana @x.com'])('asks for an email instead of sending %p', (value) => {
    render(<ForgotPassword />);
    fireEvent.changeText(email(), value);
    send();

    expect(screen.getByText(/Escribe el email de tu cuenta/)).toBeOnTheScreen();
    expect(mockRequest).not.toHaveBeenCalled();

    fireEvent.changeText(email(), 'ana@x.com');
    expect(screen.queryByText(/Escribe el email de tu cuenta/)).toBeNull();
  });

  it('shows the backend message (429) and lets the user send again', async () => {
    mockParams = { email: 'ana@x.com' };
    mockRequest.mockRejectedValueOnce(new ApiError(429, 'Demasiados intentos. Prueba más tarde.'));
    render(<ForgotPassword />);
    send();

    expect(await screen.findByText('Demasiados intentos. Prueba más tarde.')).toBeOnTheScreen();
    expect(screen.queryByText('Revisa tu correo')).toBeNull();

    send();
    expect(await screen.findByText('Revisa tu correo')).toBeOnTheScreen();
    expect(screen.queryByText('Demasiados intentos. Prueba más tarde.')).toBeNull();
  });

  it('says what to do when there is no connection (NUTRI-112)', async () => {
    mockParams = { email: 'ana@x.com' };
    mockRequest.mockRejectedValue(new ApiError(0, t('common.offlineError'), 'offline'));
    render(<ForgotPassword />);
    send();

    expect(await screen.findByText('No hay conexión. Comprueba tu conexión a internet e inténtalo de nuevo.')).toBeOnTheScreen();
    expect(screen.getByRole('alert')).toBeOnTheScreen();
  });

  it('shows the timeout hint and a generic one for an unexpected failure', async () => {
    mockParams = { email: 'ana@x.com' };
    mockRequest
      .mockRejectedValueOnce(new ApiError(0, t('common.timeoutError'), 'timeout'))
      .mockRejectedValueOnce(new TypeError('boom'));
    render(<ForgotPassword />);
    send();
    expect(await screen.findByText('Está tardando demasiado. Inténtalo dentro de un rato.')).toBeOnTheScreen();

    send();
    expect(
      await screen.findByText('Algo no ha ido bien por nuestra parte. Inténtalo dentro de un rato.'),
    ).toBeOnTheScreen();
  });

  it('offers another try after sending, keeping the email', async () => {
    mockParams = { email: 'ana@x.com' };
    render(<ForgotPassword />);
    send();
    fireEvent.press(await screen.findByRole('button', { name: 'No me ha llegado, probar otra vez' }));

    expect(email().props.value).toBe('ana@x.com');
    send();
    await waitFor(() => expect(mockRequest).toHaveBeenCalledTimes(2));
    expect(await screen.findByText('Revisa tu correo')).toBeOnTheScreen();
  });

  it('goes back to sign-in from the form and from the confirmation', async () => {
    mockParams = { email: 'ana@x.com' };
    render(<ForgotPassword />);
    fireEvent.press(screen.getByRole('button', { name: 'Volver a iniciar sesión' }));
    expect(mockDismissTo).toHaveBeenLastCalledWith('/login');

    send();
    await screen.findByText('Revisa tu correo');
    fireEvent.press(screen.getByRole('button', { name: 'Volver a iniciar sesión' }));
    expect(mockDismissTo).toHaveBeenCalledTimes(2);
  });

  it('gives the client invitation back to login', () => {
    mockParams = { code: 'K7PX9QAM' };
    render(<ForgotPassword />);
    fireEvent.press(screen.getByRole('button', { name: 'Volver a iniciar sesión' }));

    expect(mockDismissTo).toHaveBeenCalledWith({ pathname: '/login', params: { code: 'K7PX9QAM' } });
  });
});
