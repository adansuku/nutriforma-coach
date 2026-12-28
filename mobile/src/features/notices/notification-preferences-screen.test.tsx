import { act, fireEvent, render, screen, waitFor, within } from '@testing-library/react-native';
import NotificationPreferences from '@/app/(app)/notification-preferences';
import * as prefsApi from '@/api/notification-preferences';
import { ApiError } from '@/api/client';
import { touchHeight } from '@/components/ui/pressable-test-helpers';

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

  const toggle = (name: string) => screen.getByRole('switch', { name });

  it('gives every channel its own 48 px switch with its state (C22, A50)', async () => {
    render(<NotificationPreferences />);
    await screen.findByText('Tu plan está listo');

    expect(toggle('Tu plan está listo, En la app')).toBeChecked();
    expect(toggle('Tu plan está listo, Por correo')).not.toBeChecked();
    // Two athlete kinds × two channels, nothing else announced as a switch.
    expect(screen.getAllByRole('switch')).toHaveLength(4);
    expect(touchHeight(toggle('Tu plan está listo, Por correo'))).toBeGreaterThanOrEqual(48);
  });

  it('flips a switch optimistically, sends the change and confirms it briefly (C29)', async () => {
    jest.useFakeTimers();
    try {
      render(<NotificationPreferences />);
      await act(async () => {
        await jest.runOnlyPendingTimersAsync();
      });
      fireEvent.press(toggle('Tu plan está listo, Por correo'));

      expect(toggle('Tu plan está listo, Por correo')).toBeChecked();
      expect(api.updateNotificationPreferences).toHaveBeenCalledWith([
        { kind: 'plan_generated', channel: 'email', enabled: true },
      ]);
      expect(await screen.findByText('Cambio guardado')).toBeOnTheScreen();

      await act(async () => {
        jest.advanceTimersByTime(2500);
      });
      expect(screen.queryByText('Cambio guardado')).toBeNull();
    } finally {
      jest.useRealTimers();
    }
  });

  it('rolls back and shows the error under the changed row (A52)', async () => {
    api.updateNotificationPreferences.mockRejectedValueOnce(new Error('boom'));
    render(<NotificationPreferences />);
    await screen.findByText('Tu plan está listo');

    fireEvent.press(toggle('brand_new_kind, Por correo'));

    const alert = await screen.findByRole('alert');
    expect(alert).toHaveTextContent(/No pudimos guardar/);
    // The notice sits in the block of the row it belongs to, not on top.
    const rowBlock = screen.getByTestId('pref-brand_new_kind');
    expect(within(rowBlock).getByRole('alert')).toBeOnTheScreen();
    await waitFor(() => expect(toggle('brand_new_kind, Por correo')).toBeChecked());
    expect(screen.queryByText('Cambio guardado')).toBeNull();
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
    expect(screen.queryByRole('switch')).toBeNull();
    fireEvent.press(screen.getByRole('button', { name: 'Reintentar' }));
    expect(await screen.findByRole('switch', { name: 'Tu plan está listo, Por correo' })).toBeOnTheScreen();
    expect(api.getNotificationPreferences).toHaveBeenCalledTimes(2);
  });
});
