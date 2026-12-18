import React from 'react';
import { fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import Goal from '@/app/(app)/goal';
import * as goalsApi from '@/api/goals';

const mockBack = jest.fn();
jest.mock('expo-router', () => ({
  useRouter: () => ({ back: mockBack, canGoBack: () => true, replace: jest.fn() }),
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

const viable = { status: 'viable', message: null, min_weeks_required: 12, weeks_available: 20 };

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

    fireEvent.press(await screen.findByLabelText('Maratón'));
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

    await screen.findByText('¿Qué prueba quieres preparar?');
    next();
    next();
    next();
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

    await screen.findByText('¿Qué prueba quieres preparar?');
    next();
    next();
    next();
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

    await screen.findByText('¿Qué prueba quieres preparar?');
    next();
    next();
    next();
    fireEvent.press(screen.getByText('Guardar objetivo'));

    expect(await screen.findByText('No pudimos guardar el objetivo. Inténtalo de nuevo.')).toBeOnTheScreen();
  });
});
