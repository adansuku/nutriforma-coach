import React from 'react';
import { act, fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import Goal from '@/app/(app)/goal';
import * as goalsApi from '@/api/goals';

const mockBack = jest.fn();
// Refocus: the screen is a Tabs route, so it stays mounted between visits.
let mockRefocus: () => void = () => {};
jest.mock('expo-router', () => ({
  useRouter: () => ({ back: mockBack, canGoBack: () => true, replace: jest.fn() }),
  useFocusEffect: (callback: () => void | (() => void)) => {
    mockRefocus = callback;
    jest.requireActual('react').useEffect(callback, [callback]);
  },
}));
jest.mock('@/api/goals');

const mockList = goalsApi.listGoals as jest.Mock;
const mockCreate = goalsApi.createGoal as jest.Mock;
const mockUpdate = goalsApi.updateGoal as jest.Mock;
const mockDelete = goalsApi.deleteGoal as jest.Mock;

function inDays(days: number): string {
  const d = new Date();
  d.setDate(d.getDate() + days);

  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
}

function display(iso: string) {
  const [y, m, d] = iso.split('-');

  return `${d}/${m}/${y}`;
}

const viable = { status: 'ok', message: null, min_weeks_required: 12, weeks_available: 20 };

function goalFixture(overrides: Partial<goalsApi.Goal> = {}): goalsApi.Goal {
  return {
    id: 'g1',
    profile_id: 'p1',
    event_type: '10k',
    target_date: inDays(140),
    target_metric: null,
    starting_level: 'beginner',
    priority: 1,
    status: 'active',
    viability: viable,
    current_phase: null,
    ...overrides,
  };
}

function next() {
  fireEvent.press(screen.getByText('Siguiente'));
}

function back() {
  fireEvent.press(screen.getByText('Atrás'));
}

describe('Goal screen (NUTRI-028)', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockList.mockResolvedValue([]);
  });

  it('creates a goal through the four steps', async () => {
    mockCreate.mockResolvedValue(goalFixture({ event_type: 'half_marathon' }));
    const date = inDays(150);

    render(<Goal />);

    fireEvent.press(await screen.findByLabelText('Media maratón'));
    next();
    fireEvent.changeText(screen.getByLabelText('Fecha de la prueba'), display(date));
    next();
    fireEvent.press(screen.getByLabelText('Intermedio'));
    next();
    fireEvent.press(screen.getByText('Guardar objetivo'));

    await waitFor(() =>
      expect(mockCreate).toHaveBeenCalledWith({
        event_type: 'half_marathon',
        target_date: date,
        starting_level: 'intermediate',
      }),
    );
    expect(await screen.findByText('Objetivo guardado')).toBeOnTheScreen();
    expect(screen.queryByText('Cambiar la fecha')).toBeNull();
  });

  it('does not let a past or invalid date through', async () => {
    render(<Goal />);

    fireEvent.press(await screen.findByLabelText('5 km'));
    next();
    fireEvent.changeText(screen.getByLabelText('Fecha de la prueba'), display(inDays(-3)));

    expect(screen.getByText('La fecha tiene que ser posterior a hoy.')).toBeOnTheScreen();
    fireEvent.changeText(screen.getByLabelText('Fecha de la prueba'), '99/99/2030');
    expect(screen.getByText('Esa fecha no es válida. Usa día/mes/año.')).toBeOnTheScreen();
    fireEvent.press(screen.getByText('Siguiente'));
    expect(screen.getByText('¿Qué día es la prueba?')).toBeOnTheScreen();
  });

  it('opens in edit mode and saves with PATCH', async () => {
    mockList.mockResolvedValue([goalFixture()]);
    mockUpdate.mockResolvedValue(goalFixture({ event_type: 'marathon' }));

    render(<Goal />);

    await screen.findByText('Revisa tu objetivo');
    back();
    back();
    back();
    fireEvent.press(screen.getByLabelText('Maratón'));
    next();
    next();
    next();
    fireEvent.press(screen.getByText('Guardar objetivo'));

    await waitFor(() =>
      expect(mockUpdate).toHaveBeenCalledWith('g1', expect.objectContaining({ event_type: 'marathon' })),
    );
    expect(mockCreate).not.toHaveBeenCalled();
  });

  it('asks for confirmation before deleting', async () => {
    mockList.mockResolvedValue([goalFixture()]);
    mockDelete.mockResolvedValue(undefined);

    render(<Goal />);

    await screen.findByText('Revisa tu objetivo');
    fireEvent.press(screen.getByText('Eliminar objetivo'));
    expect(mockDelete).not.toHaveBeenCalled();
    expect(screen.getByText('¿Eliminar este objetivo?')).toBeOnTheScreen();

    fireEvent.press(screen.getByText('Sí, eliminar'));

    await waitFor(() => expect(mockDelete).toHaveBeenCalledWith('g1'));
    expect(mockBack).toHaveBeenCalled();
  });

  it('shows the viability warning verbatim and lets the athlete change the date', async () => {
    const message = 'Con 4 semanas no llegas a una media maratón: necesitas al menos 12.';
    mockList.mockResolvedValue([goalFixture()]);
    mockUpdate.mockResolvedValue(
      goalFixture({
        viability: { status: 'warning', message, min_weeks_required: 12, weeks_available: 4 },
      }),
    );

    render(<Goal />);

    await screen.findByText('Revisa tu objetivo');
    fireEvent.press(screen.getByText('Guardar objetivo'));

    expect(await screen.findByText(message)).toBeOnTheScreen();
    // Saved anyway: the warning never blocks.
    expect(mockUpdate).toHaveBeenCalled();

    fireEvent.press(screen.getByText('Cambiar la fecha'));
    expect(screen.getByText('¿Qué día es la prueba?')).toBeOnTheScreen();
  });

  it('shows an error and keeps the form when saving fails', async () => {
    mockList.mockResolvedValue([goalFixture()]);
    mockUpdate.mockRejectedValue(new Error('boom'));

    render(<Goal />);

    await screen.findByText('Revisa tu objetivo');
    fireEvent.press(screen.getByText('Guardar objetivo'));

    expect(await screen.findByText('No pudimos guardar el objetivo. Inténtalo de nuevo.')).toBeOnTheScreen();
  });

  it('starts over from the stored goal when reopened after saving', async () => {
    mockList.mockResolvedValue([goalFixture()]);
    mockUpdate.mockResolvedValue(goalFixture());

    render(<Goal />);

    fireEvent.press(await screen.findByText('Guardar objetivo'));
    await screen.findByText('Objetivo guardado');
    await act(async () => mockRefocus());

    expect(await screen.findByText('Revisa tu objetivo')).toBeOnTheScreen();
    expect(screen.queryByText('Objetivo guardado')).toBeNull();
  });

  it('creates a new goal when reopened after deleting the previous one', async () => {
    mockList.mockResolvedValueOnce([goalFixture()]).mockResolvedValue([]);
    mockDelete.mockResolvedValue(undefined);
    mockCreate.mockResolvedValue(goalFixture({ id: 'g2' }));
    const date = inDays(90);

    render(<Goal />);

    fireEvent.press(await screen.findByText('Eliminar objetivo'));
    fireEvent.press(screen.getByText('Sí, eliminar'));
    await waitFor(() => expect(mockBack).toHaveBeenCalled());
    await act(async () => mockRefocus());

    expect(await screen.findByText('¿Qué prueba quieres preparar?')).toBeOnTheScreen();
    expect(screen.getByLabelText('10 km')).not.toBeChecked();
    fireEvent.press(screen.getByLabelText('5 km'));
    next();
    fireEvent.changeText(screen.getByLabelText('Fecha de la prueba'), display(date));
    next();
    fireEvent.press(screen.getByLabelText('Principiante'));
    next();
    expect(screen.queryByText('Eliminar objetivo')).toBeNull();
    fireEvent.press(screen.getByText('Guardar objetivo'));

    await waitFor(() => expect(mockCreate).toHaveBeenCalled());
    expect(mockUpdate).not.toHaveBeenCalled();
  });

  it('asks for the level first when the stored goal has none', async () => {
    mockList.mockResolvedValue([goalFixture({ starting_level: null })]);

    render(<Goal />);

    expect(await screen.findByText('¿Desde qué nivel partes?')).toBeOnTheScreen();
  });

  it('offers a retry when the goal cannot be loaded', async () => {
    mockList.mockRejectedValueOnce(new Error('offline')).mockResolvedValue([goalFixture()]);

    render(<Goal />);

    fireEvent.press(await screen.findByText('Reintentar'));
    expect(await screen.findByText('Revisa tu objetivo')).toBeOnTheScreen();
  });
});
