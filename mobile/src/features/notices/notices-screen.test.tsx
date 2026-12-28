import { fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import Notices from '@/app/(app)/notices';
import * as noticesApi from '@/api/notices';
import { ApiError } from '@/api/client';
import { Pressed } from '@/constants/theme';
import { pressableStyle } from '@/components/ui/pressable-test-helpers';

const mockPush = jest.fn();
jest.mock('expo-router', () => {
  const { useEffect } = jest.requireActual('react');
  return {
    useRouter: () => ({ push: mockPush, back: jest.fn(), replace: jest.fn(), canGoBack: () => true }),
    useFocusEffect: (cb: () => void) => useEffect(cb, [cb]),
  };
});
jest.mock('@/api/notices');

const api = noticesApi as jest.Mocked<typeof noticesApi>;

const list = (notices: noticesApi.Notice[]) => ({
  unread_count: notices.filter((n) => n.read_at === null).length,
  notices,
});

const notice = (over: Partial<noticesApi.Notice>): noticesApi.Notice => ({
  id: 'n1',
  kind: 'plan_generated',
  payload: { week: 4 },
  read_at: null,
  created_at: new Date().toISOString(),
  ...over,
});

describe('Notices screen', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    api.markRead.mockResolvedValue();
    api.markAllRead.mockResolvedValue();
  });

  it('shows the empty state', async () => {
    api.listNotices.mockResolvedValue(list([]));
    render(<Notices />);

    expect(await screen.findByText('Todo al día')).toBeOnTheScreen();
    expect(screen.queryByText('Marcar todo como leído')).toBeNull();
  });

  it('shows an error with retry when loading fails', async () => {
    api.listNotices.mockRejectedValueOnce(new Error('boom'));
    render(<Notices />);

    expect(await screen.findByText('No hemos podido cargar esto')).toBeOnTheScreen();
    api.listNotices.mockResolvedValue(list([]));
    fireEvent.press(screen.getByRole('button', { name: 'Reintentar' }));
    expect(await screen.findByText('Todo al día')).toBeOnTheScreen();
  });

  it('renders rows with text, unread dot and a generic fallback', async () => {
    api.listNotices.mockResolvedValue(
      list([notice({}), notice({ id: 'n2', kind: 'mystery', read_at: '2026-12-18T10:00:00Z' })]),
    );
    render(<Notices />);

    expect(await screen.findByText('Tu plan está listo')).toBeOnTheScreen();
    expect(screen.getByText('Hemos preparado tu plan de la semana 4.')).toBeOnTheScreen();
    expect(screen.getByText('Novedad')).toBeOnTheScreen();
    expect(screen.getAllByTestId('unread-dot')).toHaveLength(1);
  });

  it('gives a chevron only to rows that lead somewhere, and no selected fill (C27)', async () => {
    api.listNotices.mockResolvedValue(
      list([notice({}), notice({ id: 'n2', kind: 'mystery', read_at: '2026-12-18T10:00:00Z' })]),
    );
    render(<Notices />);

    await screen.findByText('Tu plan está listo');
    expect(screen.getAllByTestId('notice-chevron')).toHaveLength(1);
    // A read notice without a destination is plain text, not a button.
    expect(screen.queryByRole('button', { name: /^Novedad/ })).toBeNull();
    expect(screen.getByRole('button', { name: /^Sin leer\. Tu plan está listo/ })).toBeOnTheScreen();
  });

  it('says to check the connection when offline, and reloads on Reintentar', async () => {
    api.listNotices.mockRejectedValueOnce(new ApiError(0, 'offline', 'offline'));
    render(<Notices />);

    expect(await screen.findByText('Sin conexión')).toBeOnTheScreen();
    expect(screen.getByText('Comprueba tu conexión a internet y pulsa Reintentar.')).toBeOnTheScreen();
    // A failed load is never read as «no notices».
    expect(screen.queryByText('Todo al día')).toBeNull();

    api.listNotices.mockResolvedValue(list([]));
    fireEvent.press(screen.getByRole('button', { name: 'Reintentar' }));
    expect(await screen.findByText('Todo al día')).toBeOnTheScreen();
    expect(api.listNotices).toHaveBeenCalledTimes(2);
  });

  it('says to wait when the request timed out', async () => {
    api.listNotices.mockRejectedValueOnce(new ApiError(0, 'timeout', 'timeout'));
    render(<Notices />);

    expect(await screen.findByText('Está tardando demasiado')).toBeOnTheScreen();
    expect(screen.getByRole('button', { name: 'Reintentar' })).toBeOnTheScreen();
  });

  it('shows list skeletons under the header while loading', () => {
    api.listNotices.mockReturnValue(new Promise(() => {}));
    render(<Notices />);

    expect(screen.getByLabelText('Cargando…')).toBeOnTheScreen();
    expect(screen.getByRole('header', { name: 'Avisos' })).toBeOnTheScreen();
  });

  it('marks a row read optimistically and navigates', async () => {
    api.listNotices.mockResolvedValue(list([notice({ kind: 'checkin_pending', payload: { week: 4 } })]));
    render(<Notices />);

    fireEvent.press(await screen.findByRole('button', { name: /Toca hacer el check-in/ }));

    expect(api.markRead).toHaveBeenCalledWith('n1');
    expect(mockPush).toHaveBeenCalledWith('/(app)/checkin');
    await waitFor(() => expect(screen.queryByTestId('unread-dot')).toBeNull());
  });

  it('opens Check-in from a coach comment, where the review is shown (NUTRI-111)', async () => {
    api.listNotices.mockResolvedValue(list([notice({ kind: 'coach_comment', payload: { comment: 'Bien!' } })]));
    render(<Notices />);

    fireEvent.press(await screen.findByRole('button', { name: /Comentario de tu entrenador/ }));

    expect(api.markRead).toHaveBeenCalledWith('n1');
    expect(mockPush).toHaveBeenCalledWith('/(app)/checkin');
  });

  it('keeps the header with «back» and the preferences on the load error (A7)', async () => {
    api.listNotices.mockRejectedValue(new Error('boom'));
    render(<Notices />);

    expect(await screen.findByText('No hemos podido cargar esto')).toBeOnTheScreen();
    expect(screen.getByRole('header', { name: 'Avisos' })).toBeOnTheScreen();
    expect(screen.getByRole('button', { name: 'Atrás' })).toBeOnTheScreen();
    expect(screen.getByRole('button', { name: 'Preferencias de avisos' })).toBeOnTheScreen();
  });

  it('marks all as read and confirms it (C29)', async () => {
    api.listNotices.mockResolvedValue(list([notice({}), notice({ id: 'n2' })]));
    render(<Notices />);

    fireEvent.press(await screen.findByRole('button', { name: 'Marcar todo como leído' }));

    expect(api.markAllRead).toHaveBeenCalled();
    await waitFor(() => expect(screen.queryAllByTestId('unread-dot')).toHaveLength(0));
    expect(screen.queryByText('Marcar todo como leído')).toBeNull();
    expect(await screen.findByText('Todos los avisos están leídos')).toBeOnTheScreen();
  });

  it('says so and puts the notices back as unread when marking all fails (C29)', async () => {
    api.listNotices.mockResolvedValue(list([notice({}), notice({ id: 'n2', read_at: '2026-12-18T10:00:00Z' })]));
    api.markAllRead.mockRejectedValueOnce(new Error('boom'));
    render(<Notices />);

    fireEvent.press(await screen.findByRole('button', { name: 'Marcar todo como leído' }));

    expect(await screen.findByRole('alert')).toHaveTextContent(/No pudimos marcar los avisos como leídos/);
    expect(screen.getAllByTestId('unread-dot')).toHaveLength(1);
    expect(screen.getByRole('button', { name: 'Marcar todo como leído' })).toBeOnTheScreen();
    expect(screen.queryByText('Todos los avisos están leídos')).toBeNull();
  });

  it('dims a pressed row with the shared Pressed token (T2)', async () => {
    api.listNotices.mockResolvedValue(list([notice({})]));
    render(<Notices />);

    const row = await screen.findByRole('button', { name: /Tu plan está listo/ });
    expect(pressableStyle(row, true).opacity).toBe(Pressed.opacity);
    expect(pressableStyle(row, false).opacity).toBeUndefined();
  });

  it('opens the preferences from the icon button in the header (C26)', async () => {
    api.listNotices.mockResolvedValue(list([]));
    render(<Notices />);
    await screen.findByText('Todo al día');

    fireEvent.press(screen.getByRole('button', { name: 'Preferencias de avisos' }));

    expect(mockPush).toHaveBeenCalledWith('/(app)/notification-preferences');
  });

  it('shows how many are unread next to «Marcar todo como leído»', async () => {
    api.listNotices.mockResolvedValue(list([notice({}), notice({ id: 'n2' })]));
    render(<Notices />);

    expect(await screen.findByText('2 sin leer')).toBeOnTheScreen();
    expect(screen.getAllByRole('button', { name: 'Marcar todo como leído' })).toHaveLength(1);
  });

  it('keeps the header with «back» and the preferences while loading (A7)', () => {
    api.listNotices.mockReturnValue(new Promise(() => {}));
    render(<Notices />);

    expect(screen.getByRole('header', { name: 'Avisos' })).toBeOnTheScreen();
    expect(screen.getByRole('button', { name: 'Atrás' })).toBeOnTheScreen();
    expect(screen.getByRole('button', { name: 'Preferencias de avisos' })).toBeOnTheScreen();
  });
});
