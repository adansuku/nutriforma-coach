import { fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import NotificationPreferences from '@/app/(app)/notification-preferences';
import * as prefsApi from '@/api/notification-preferences';
import { ApiError } from '@/api/client';

jest.mock('expo-router', () => {
  const { useEffect } = jest.requireActual('react');
  return {
    useFocusEffect: (cb: () => void) => useEffect(cb, [cb]),
    useRouter: () => ({ push: jest.fn(), back: jest.fn(), replace: jest.fn(), canGoBack: () => true }),
  };
});
jest.mock('@/api/notification-preferences');

const api = prefsApi as jest.Mocked<typeof prefsApi>;

const list = {
  preferences: [
    { kind: 'plan_generated', channels: { in_app: true, email: false, push: false } },
    { kind: 'brand_new_kind', channels: { in_app: true, email: true, push: false } },
    { kind: 'checkin_received', channels: { in_app: true, email: true, push: false } },
    { kind: 'daily_digest', channels: { in_app: false, email: true, push: false } },
  ],
};

describe('NotificationPreferences screen', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    api.getNotificationPreferences.mockResolvedValue(list);
    api.updateNotificationPreferences.mockResolvedValue(list);
  });

  it('renders labels per kind, falls back to the raw kind and offers no push switch', async () => {
    render(<NotificationPreferences />);

    expect(await screen.findByText('Tu plan está listo')).toBeOnTheScreen();
    expect(screen.getByText('brand_new_kind')).toBeOnTheScreen();
    // One row per notice with both channels; the column titles sit once on top (A53).
    expect(screen.getByLabelText('Tu plan está listo, En la app')).toBeOnTheScreen();
    expect(screen.getByLabelText('brand_new_kind, Por correo')).toBeOnTheScreen();
    expect(screen.queryByText(/push/i)).toBeNull();
    // A coach's own kinds belong to the /admin panel, not to the athlete app.
    expect(screen.queryByText('checkin_received')).toBeNull();
    expect(screen.queryByText('daily_digest')).toBeNull();
  });

  it('flips a switch optimistically and sends the change', async () => {
    render(<NotificationPreferences />);
    const sw = await screen.findByLabelText('Tu plan está listo, Por correo');
    expect(sw.props.value).toBe(false);

    fireEvent(sw, 'valueChange', true);

    expect(screen.getByLabelText('Tu plan está listo, Por correo').props.value).toBe(true);
    expect(api.updateNotificationPreferences).toHaveBeenCalledWith([
      { kind: 'plan_generated', channel: 'email', enabled: true },
    ]);
  });

  it('rolls back and shows an error when saving fails', async () => {
    api.updateNotificationPreferences.mockRejectedValueOnce(new Error('boom'));
    render(<NotificationPreferences />);

    fireEvent(await screen.findByLabelText('Tu plan está listo, Por correo'), 'valueChange', true);

    expect(await screen.findByText(/No pudimos guardar/)).toBeOnTheScreen();
    await waitFor(() => expect(screen.getByLabelText('Tu plan está listo, Por correo').props.value).toBe(false));
  });

  it('shows a skeleton under the header while loading', () => {
    api.getNotificationPreferences.mockReturnValue(new Promise(() => {}));
    render(<NotificationPreferences />);

    expect(screen.getByLabelText('Cargando…')).toBeOnTheScreen();
    expect(screen.getByText('Preferencias de avisos')).toBeOnTheScreen();
  });

  it('shows a retry when loading fails', async () => {
    api.getNotificationPreferences.mockRejectedValueOnce(new Error('boom'));
    render(<NotificationPreferences />);

    expect(await screen.findByText('No hemos podido cargar esto')).toBeOnTheScreen();
    fireEvent.press(screen.getByText('Reintentar'));
    expect(await screen.findByText('Tu plan está listo')).toBeOnTheScreen();
  });

  it('says to check the connection when offline, without any switch', async () => {
    api.getNotificationPreferences.mockRejectedValueOnce(new ApiError(0, 'offline', 'offline'));
    render(<NotificationPreferences />);

    expect(await screen.findByText('Sin conexión')).toBeOnTheScreen();
    expect(screen.queryByLabelText('Tu plan está listo, Por correo')).toBeNull();
    fireEvent.press(screen.getByRole('button', { name: 'Reintentar' }));
    expect(await screen.findByLabelText('Tu plan está listo, Por correo')).toBeOnTheScreen();
    expect(api.getNotificationPreferences).toHaveBeenCalledTimes(2);
  });
});
