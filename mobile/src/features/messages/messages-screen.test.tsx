import { act, fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import { AppState } from 'react-native';
import Messages from '@/app/(app)/messages';
import { ApiError } from '@/api/client';
import * as messagesApi from '@/api/messages';
import * as plansApi from '@/api/plans';
import { touchHeight, withPlatform } from '@/components/ui/pressable-test-helpers';

const mockPush = jest.fn();
jest.mock('expo-router', () => {
  const { useEffect } = jest.requireActual('react');
  return {
    useRouter: () => ({ push: mockPush, back: jest.fn(), replace: jest.fn(), canGoBack: () => true }),
    useFocusEffect: (cb: () => void | (() => void)) => useEffect(cb, [cb]),
  };
});
jest.mock('@/api/messages', () => ({
  ...jest.requireActual('@/api/messages'),
  listMessages: jest.fn(),
  sendMessage: jest.fn(),
  markConversationRead: jest.fn(),
}));
jest.mock('@/api/plans');

const api = messagesApi as jest.Mocked<typeof messagesApi>;
const plans = plansApi as jest.Mocked<typeof plansApi>;

const message = (over: Partial<messagesApi.Message>): messagesApi.Message => ({
  id: 'm1',
  conversation_id: 'c1',
  from: 'coach',
  mine: false,
  sender: { id: 'u1', name: 'Ana' },
  body: 'Buen trabajo',
  image_url: null,
  session_id: null,
  meal_id: null,
  anchor: null,
  created_at: new Date().toISOString(),
  ...over,
});

const list = (messages: messagesApi.Message[], over: Partial<messagesApi.MessageList> = {}): messagesApi.MessageList => ({
  messages,
  unread_count: 0,
  read_only: false,
  poll_interval_seconds: 15,
  ...over,
});

describe('Messages screen', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    api.markConversationRead.mockResolvedValue({ unread_count: 0, read_at: 'x' });
  });

  it('shows the empty state with the composer', async () => {
    api.listMessages.mockResolvedValue(list([]));
    render(<Messages />);
    expect(await screen.findByText('Aún no hay mensajes')).toBeOnTheScreen();
    expect(screen.getByLabelText('Escribe un mensaje')).toBeOnTheScreen();
  });

  it('shows an empty state without a coach (404) and no composer', async () => {
    api.listMessages.mockRejectedValue(new ApiError(404, 'not found'));
    render(<Messages />);
    expect(await screen.findByText('Todavía no tienes entrenador')).toBeOnTheScreen();
    expect(screen.queryByLabelText('Escribe un mensaje')).toBeNull();
  });

  it('shows an error with retry', async () => {
    api.listMessages.mockRejectedValueOnce(new Error('boom'));
    render(<Messages />);
    expect(await screen.findByText('No hemos podido cargar esto')).toBeOnTheScreen();
    // A thread that never loaded cannot be answered (C31).
    expect(screen.queryByLabelText('Escribe un mensaje')).toBeNull();
    api.listMessages.mockResolvedValue(list([]));
    fireEvent.press(screen.getByRole('button', { name: 'Reintentar' }));
    expect(await screen.findByText('Aún no hay mensajes')).toBeOnTheScreen();
  });

  it('shows bubble skeletons and no composer while the thread loads (C32)', () => {
    api.listMessages.mockReturnValue(new Promise(() => {}));
    render(<Messages />);
    expect(screen.getByLabelText('Cargando…')).toBeOnTheScreen();
    expect(screen.queryByLabelText('Escribe un mensaje')).toBeNull();
  });

  it('says to check the connection when offline', async () => {
    api.listMessages.mockRejectedValue(new ApiError(0, 'offline', 'offline'));
    render(<Messages />);
    expect(await screen.findByText('Sin conexión')).toBeOnTheScreen();
    expect(screen.getByRole('button', { name: 'Reintentar' })).toBeOnTheScreen();
  });

  it('renders messages and marks the thread read when there are unread ones', async () => {
    api.listMessages.mockResolvedValue(list([message({})], { unread_count: 1 }));
    render(<Messages />);
    expect(await screen.findByText('Buen trabajo')).toBeOnTheScreen();
    await waitFor(() => expect(api.markConversationRead).toHaveBeenCalledTimes(1));
  });

  it('sends a message and appends it', async () => {
    api.listMessages.mockResolvedValue(list([]));
    api.sendMessage.mockResolvedValue(message({ id: 'm2', mine: true, from: 'client', body: 'Hola' }));
    render(<Messages />);
    fireEvent.changeText(await screen.findByLabelText('Escribe un mensaje'), '  Hola ');
    fireEvent.press(screen.getByRole('button', { name: 'Enviar' }));
    expect(await screen.findByText('Hola')).toBeOnTheScreen();
    expect(api.sendMessage).toHaveBeenCalledWith('Hola');
  });

  it('keeps the draft and reports a send failure', async () => {
    api.listMessages.mockResolvedValue(list([]));
    api.sendMessage.mockRejectedValue(new Error('boom'));
    render(<Messages />);
    fireEvent.changeText(await screen.findByLabelText('Escribe un mensaje'), 'Hola');
    fireEvent.press(screen.getByRole('button', { name: 'Enviar' }));
    expect(await screen.findByText(/No pudimos enviar/)).toBeOnTheScreen();
    expect(screen.getByLabelText('Escribe un mensaje').props.value).toBe('Hola');
  });

  it('sends with Enter on web and keeps Shift+Enter for a newline (C34)', async () => {
    api.listMessages.mockResolvedValue(list([]));
    api.sendMessage.mockResolvedValue(message({ id: 'm2', mine: true, from: 'client', body: 'Hola' }));
    await withPlatform('web', async () => {
      render(<Messages />);
      const input = await screen.findByLabelText('Escribe un mensaje');
      fireEvent.changeText(input, 'Hola');

      fireEvent(input, 'keyPress', { nativeEvent: { key: 'Enter', shiftKey: true }, preventDefault: jest.fn() });
      expect(api.sendMessage).not.toHaveBeenCalled();

      const preventDefault = jest.fn();
      fireEvent(input, 'keyPress', { nativeEvent: { key: 'Enter' }, preventDefault });
      expect(preventDefault).toHaveBeenCalled();
      expect(await screen.findByText('Hola')).toBeOnTheScreen();
      expect(api.sendMessage).toHaveBeenCalledWith('Hola');
    });
  });

  it('blocks sending over 2000 characters and empty drafts', async () => {
    api.listMessages.mockResolvedValue(list([]));
    render(<Messages />);
    const input = await screen.findByLabelText('Escribe un mensaje');
    fireEvent.press(screen.getByRole('button', { name: 'Enviar' }));
    fireEvent.changeText(input, 'a'.repeat(2001));
    fireEvent.press(screen.getByRole('button', { name: 'Enviar' }));
    expect(screen.getByText(/no puede pasar de 2000/)).toBeOnTheScreen();
    expect(api.sendMessage).not.toHaveBeenCalled();
  });

  it('is read-only for an archived link', async () => {
    api.listMessages.mockResolvedValue(list([message({})], { read_only: true }));
    render(<Messages />);
    expect(await screen.findByText(/puedes leer la conversación/)).toBeOnTheScreen();
    expect(screen.queryByLabelText('Escribe un mensaje')).toBeNull();
  });

  it('opens the session an anchored message talks about', async () => {
    api.listMessages.mockResolvedValue(
      list([message({ anchor: { type: 'session', id: 's1', date: '2026-12-21', title: 'Fuerza' } })]),
    );
    plans.latestTrainingPlan.mockResolvedValue({ id: 't1', sessions: [{ id: 's1' }] } as never);
    render(<Messages />);
    const link = await screen.findByRole('button', { name: /Abrir: Sobre tu entreno/ });
    // A full touch target inside the bubble (C30).
    expect(touchHeight(link)).toBeGreaterThanOrEqual(48);
    fireEvent.press(link);
    await waitFor(() =>
      expect(mockPush).toHaveBeenCalledWith({
        pathname: '/(app)/training/[id]',
        params: { id: 't1', sessionId: 's1' },
      }),
    );
  });

  it('falls back to Hoy when the anchor is no longer in the plan', async () => {
    api.listMessages.mockResolvedValue(
      list([message({ anchor: { type: 'meal', id: 'm9', date: null, title: 'Pollo' } })]),
    );
    plans.latestNutritionPlan.mockResolvedValue({ id: 'n1', meals: [] } as never);
    render(<Messages />);
    fireEvent.press(await screen.findByRole('button', { name: /Abrir: Sobre tu comida/ }));
    await waitFor(() => expect(mockPush).toHaveBeenCalledWith('/(app)/plan'));
    expect(screen.getByText(/ya no está en tu plan/)).toBeOnTheScreen();
  });

  describe('polling', () => {
    let appStateHandler: ((state: string) => void) | null;
    beforeEach(() => {
      jest.useFakeTimers();
      appStateHandler = null;
      jest.spyOn(AppState, 'addEventListener').mockImplementation(((_: string, handler: (s: string) => void) => {
        appStateHandler = handler;
        return { remove: jest.fn() };
      }) as never);
      Object.defineProperty(AppState, 'currentState', { value: 'active', configurable: true });
    });
    afterEach(() => {
      jest.useRealTimers();
      jest.restoreAllMocks();
    });

    it('polls with the after cursor every interval, merges, and pauses in background', async () => {
      const first = message({ id: 'a', created_at: '2026-12-18T10:00:00.000001Z' });
      api.listMessages.mockResolvedValueOnce(list([first], { poll_interval_seconds: 10 }));
      render(<Messages />);
      expect(await screen.findByText('Buen trabajo')).toBeOnTheScreen();

      api.listMessages.mockResolvedValue(list([message({ id: 'b', body: 'Nuevo', created_at: '2026-12-18T10:05:00.000001Z' })]));
      await act(async () => {
        jest.advanceTimersByTime(10_000);
      });
      expect(api.listMessages).toHaveBeenLastCalledWith({ after: '2026-12-18T10:00:00.000001Z' });
      expect(await screen.findByText('Nuevo')).toBeOnTheScreen();

      // Background: the timer stops.
      const calls = api.listMessages.mock.calls.length;
      act(() => appStateHandler?.('background'));
      await act(async () => {
        jest.advanceTimersByTime(60_000);
      });
      expect(api.listMessages).toHaveBeenCalledTimes(calls);

      // Back to the foreground: immediate poll.
      await act(async () => {
        appStateHandler?.('active');
      });
      expect(api.listMessages).toHaveBeenCalledTimes(calls + 1);
    });
  });
});
