import React from 'react';
import { act, fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import Goal from '@/app/(app)/goal';
import * as goalsApi from '@/api/goals';
import * as profileApi from '@/api/profile';
import { ApiError } from '@/api/client';
import * as Reanimated from 'react-native-reanimated';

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
jest.mock('@/api/profile');

const mockList = goalsApi.listGoals as jest.Mock;
const mockCreate = goalsApi.createGoal as jest.Mock;
const mockUpdate = goalsApi.updateGoal as jest.Mock;
const mockDelete = goalsApi.deleteGoal as jest.Mock;
const mockGetProfile = profileApi.getProfile as jest.Mock;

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
    mockGetProfile.mockResolvedValue({ sport: 'road' });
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

  describe('date field and steps (NUTRI-113)', () => {
    afterEach(() => jest.restoreAllMocks());

    it('puts the «/» in while typing digits on a number pad (A46)', async () => {
      render(<Goal />);
      fireEvent.press(await screen.findByLabelText('5 km'));
      next();

      const field = screen.getByLabelText('Fecha de la prueba');
      expect(field.props.keyboardType).toBe('number-pad');
      fireEvent.changeText(field, '1506');
      expect(screen.getByLabelText('Fecha de la prueba').props.value).toBe('15/06');
      fireEvent.changeText(field, '15062099');
      expect(screen.getByLabelText('Fecha de la prueba').props.value).toBe('15/06/2099');
      // The example is computed (always ahead), never a fixed year.
      expect(screen.getByLabelText('Fecha de la prueba').props.placeholder).toMatch(/^15\/06\/\d{4}$/);
    });

    it('titles each step as a header and slides it in', async () => {
      render(<Goal />);
      expect(await screen.findByRole('header', { name: '¿Qué prueba quieres preparar?' })).toBeOnTheScreen();
      expect(screen.getByTestId('goal-step').props.entering).toBeDefined();
    });

    it('changes step without motion under Reduce Motion', async () => {
      jest.spyOn(Reanimated, 'useReducedMotion').mockReturnValue(true);
      render(<Goal />);
      fireEvent.press(await screen.findByLabelText('5 km'));
      next();
      expect(screen.getByRole('header', { name: '¿Qué día es la prueba?' })).toBeOnTheScreen();
      expect(screen.getByTestId('goal-step').props.entering).toBeUndefined();
    });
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

  it('keeps the confirmation open with the reason when deleting fails (A44, A47)', async () => {
    mockList.mockResolvedValue([goalFixture()]);
    mockDelete.mockRejectedValue(new Error('offline'));

    render(<Goal />);

    await screen.findByText('Revisa tu objetivo');
    fireEvent.press(screen.getByText('Eliminar objetivo'));
    fireEvent.press(screen.getByText('Sí, eliminar'));

    expect(await screen.findByText('No pudimos eliminar el objetivo. Inténtalo de nuevo.')).toBeOnTheScreen();
    expect(screen.getByText('¿Eliminar este objetivo?')).toBeOnTheScreen();
    expect(mockBack).not.toHaveBeenCalled();

    fireEvent.press(screen.getByText('Cancelar'));
    expect(screen.queryByText('¿Eliminar este objetivo?')).toBeNull();
    expect(screen.queryByText('No pudimos eliminar el objetivo. Inténtalo de nuevo.')).toBeNull();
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

  it('shows a skeleton under the header while loading', () => {
    mockList.mockReturnValue(new Promise(() => {}));

    render(<Goal />);

    expect(screen.getByLabelText('Cargando…')).toBeOnTheScreen();
    expect(screen.queryByText('Siguiente')).toBeNull();
  });

  it('offers a retry when the goal cannot be loaded', async () => {
    mockList.mockRejectedValueOnce(new Error('offline')).mockResolvedValue([goalFixture()]);

    render(<Goal />);

    expect(await screen.findByText('No hemos podido cargar esto')).toBeOnTheScreen();
    expect(screen.queryByText('Guardar objetivo')).toBeNull();
    fireEvent.press(screen.getByText('Reintentar'));
    expect(await screen.findByText('Revisa tu objetivo')).toBeOnTheScreen();
  });

  describe('event options by sport (NUTRI-115)', () => {
    const RACES = ['5 km', '10 km', 'Media maratón', 'Maratón'];
    const COMPETITION = 'Otra prueba o competición';

    const optionLabels = () => screen.getAllByRole('radio').map((option) => option.props.accessibilityLabel);

    it.each(['gym', 'strength', 'padel', 'hyrox'])('offers only the competition, already chosen, for %s (A45, B48)', async (sport) => {
      mockGetProfile.mockResolvedValue({ sport });

      render(<Goal />);

      await screen.findByText('¿Qué prueba quieres preparar?');
      expect(optionLabels()).toEqual([COMPETITION]);
      expect(screen.getByLabelText(COMPETITION)).toBeChecked();
      expect(screen.getByText('Siguiente')).toBeEnabled();
    });

    it('keeps a race stored before for a non-running sport', async () => {
      mockGetProfile.mockResolvedValue({ sport: 'gym' });
      mockList.mockResolvedValue([goalFixture({ event_type: '10k' })]);

      render(<Goal />);

      await screen.findByText('Revisa tu objetivo');
      back();
      back();
      back();
      expect(optionLabels()).toEqual(['10 km', COMPETITION]);
      expect(screen.getByLabelText('10 km')).toBeChecked();
    });

    it.each(['trail', 'road'])('offers the races and the competition last for %s', async (sport) => {
      mockGetProfile.mockResolvedValue({ sport });

      render(<Goal />);

      await screen.findByText('¿Qué prueba quieres preparar?');
      expect(optionLabels()).toEqual([...RACES, COMPETITION]);
    });

    it.each([
      ['there is no profile', () => mockGetProfile.mockResolvedValue(null)],
      ['the profile has no sport', () => mockGetProfile.mockResolvedValue({ sport: null })],
      ['the profile fails', () => mockGetProfile.mockRejectedValue(new Error('offline'))],
    ])('still shows every option, competition last, when %s', async (_, arrange) => {
      arrange();

      render(<Goal />);

      await screen.findByText('¿Qué prueba quieres preparar?');
      expect(optionLabels()).toEqual([...RACES, COMPETITION]);
      expect(screen.queryByText('Reintentar')).toBeNull();
    });

    it('stops waiting for a slow profile and never reorders the options afterwards', async () => {
      jest.useFakeTimers();
      try {
        let resolveProfile: (profile: { sport: string }) => void = () => {};
        mockGetProfile.mockReturnValue(new Promise((resolve) => { resolveProfile = resolve; }));

        render(<Goal />);
        await act(async () => { await jest.advanceTimersByTimeAsync(1000); });
        expect(screen.queryByRole('radio')).toBeNull();

        await act(async () => { await jest.advanceTimersByTimeAsync(1000); });
        expect(optionLabels()).toEqual([...RACES, COMPETITION]);

        await act(async () => resolveProfile({ sport: 'gym' }));
        expect(optionLabels()).toEqual([...RACES, COMPETITION]);
      } finally {
        jest.useRealTimers();
      }
    });

    it('creates a competition goal and names it in the summary', async () => {
      mockGetProfile.mockResolvedValue({ sport: 'gym' });
      mockCreate.mockResolvedValue(goalFixture({ event_type: 'competition' }));
      const date = inDays(60);

      render(<Goal />);

      fireEvent.press(await screen.findByLabelText(COMPETITION));
      next();
      fireEvent.changeText(screen.getByLabelText('Fecha de la prueba'), display(date));
      next();
      fireEvent.press(screen.getByLabelText('Intermedio'));
      next();
      expect(screen.getByLabelText(`Prueba: ${COMPETITION}`)).toBeOnTheScreen();
      fireEvent.press(screen.getByText('Guardar objetivo'));

      await waitFor(() =>
        expect(mockCreate).toHaveBeenCalledWith({
          event_type: 'competition',
          target_date: date,
          starting_level: 'intermediate',
        }),
      );
    });

    it('keeps an event outside the options as stored, with none selected', async () => {
      mockList.mockResolvedValue([goalFixture({ event_type: 'trail' })]);

      render(<Goal />);

      expect(await screen.findByLabelText('Prueba: trail')).toBeOnTheScreen();
      back();
      back();
      back();
      for (const option of screen.getAllByRole('radio')) expect(option).not.toBeChecked();
      expect(screen.getByText('Siguiente')).toBeEnabled();
    });
  });

  it('says to check the connection when offline, without the form', async () => {
    mockList.mockRejectedValueOnce(new ApiError(0, 'offline', 'offline')).mockResolvedValue([goalFixture()]);

    render(<Goal />);

    expect(await screen.findByText('Sin conexión')).toBeOnTheScreen();
    expect(screen.getByText('Comprueba tu conexión a internet y pulsa Reintentar.')).toBeOnTheScreen();
    expect(screen.queryByText('Siguiente')).toBeNull();
    expect(screen.queryByText('Guardar objetivo')).toBeNull();
    fireEvent.press(screen.getByText('Reintentar'));
    expect(await screen.findByText('Revisa tu objetivo')).toBeOnTheScreen();
    expect(mockList).toHaveBeenCalledTimes(2);
  });
});
