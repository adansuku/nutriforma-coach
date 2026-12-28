import React from 'react';
import { act, fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import { Modal, StyleSheet } from 'react-native';
import * as Reanimated from 'react-native-reanimated';
import Progress from '@/app/(app)/progress';
import * as goalsApi from '@/api/goals';
import { ApiError } from '@/api/client';
import * as measurementsApi from '@/api/measurements';
import { AppMaxWidth } from '@/constants/theme';
import { loadSportName } from '@/features/progress/sport';

// Every block of the screen reloads on focus: keep all their callbacks so a
// simulated focus refreshes them all, like expo-router does.
const mockFocusCallbacks = new Set<() => void>();
const mockRefocus = () => mockFocusCallbacks.forEach((callback) => callback());
const mockPush = jest.fn();
jest.mock('expo-router', () => ({
  useRouter: () => ({ push: mockPush }),
  useFocusEffect: (callback: () => void) => {
    jest.requireActual('react').useEffect(() => {
      mockFocusCallbacks.add(callback);
      callback();
      return () => {
        mockFocusCallbacks.delete(callback);
      };
    }, [callback]);
  },
}));
jest.mock('@/api/measurements');
jest.mock('@/api/goals');
jest.mock('@/features/progress/sport');

const mockLoadSportName = loadSportName as jest.Mock;

const mockListMeasurements = measurementsApi.listMeasurements as jest.Mock;
const mockGetProgress = measurementsApi.getProgress as jest.Mock;
const mockCreateMeasurement = measurementsApi.createMeasurement as jest.Mock;
const mockListGoals = goalsApi.listGoals as jest.Mock;

const emptySeries = { weight: [], adherence: [], performance: [], energy: [] };

const weightSeries = {
  ...emptySeries,
  weight: [
    { date: '2026-10-01', value: 79.6 },
    { date: '2026-10-25', value: 78.4 },
  ],
};

// Dates derived from today so the suite does not rot with the calendar.
function inDays(days: number): string {
  const date = new Date();
  date.setDate(date.getDate() + days);

  return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}-${String(date.getDate()).padStart(2, '0')}`;
}

const goal = {
  id: 'g1',
  profile_id: 'p1',
  event_type: 'half_marathon',
  target_date: inDays(42),
  target_metric: null,
  starting_level: null,
  priority: 1,
  status: 'active',
  viability: {
    status: 'viable',
    message: 'Tienes margen suficiente para prepararla.',
    min_weeks_required: 12,
    weeks_available: 6,
  },
  current_phase: { phase_type: 'build', starts_on: inDays(-7), ends_on: inDays(14) },
};

describe('Progress screen', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockListMeasurements.mockResolvedValue([]);
    mockGetProgress.mockResolvedValue(emptySeries);
    mockListGoals.mockResolvedValue([]);
    mockCreateMeasurement.mockResolvedValue({ id: 'm1' });
    mockLoadSportName.mockResolvedValue(null);
  });

  describe('states (NUTRI-112)', () => {
    const offline = () => new ApiError(0, 'offline', 'offline');
    const serverDown = () => new ApiError(500, 'boom');

    it('shows a skeleton under the header while loading, no spinner nor empty copy (C21)', () => {
      const pending = new Promise(() => {});
      mockListMeasurements.mockReturnValue(pending);
      mockGetProgress.mockReturnValue(pending);
      mockListGoals.mockReturnValue(pending);

      render(<Progress />);

      expect(screen.getByRole('header', { name: 'Progreso' })).toBeOnTheScreen();
      expect(screen.getAllByLabelText('Cargando…').length).toBeGreaterThan(0);
      expect(screen.queryByText('Aún no tienes medidas')).toBeNull();
      expect(screen.queryByText('Crear objetivo')).toBeNull();
    });

    it('shows one error with Reintentar when nothing loads, never «Crear objetivo» (C12)', async () => {
      mockListMeasurements.mockRejectedValue(serverDown());
      mockGetProgress.mockRejectedValue(serverDown());
      mockListGoals.mockRejectedValue(serverDown());

      render(<Progress />);

      expect(await screen.findByText('No hemos podido cargar esto')).toBeOnTheScreen();
      expect(screen.getByRole('header', { name: 'Progreso' })).toBeOnTheScreen();
      expect(screen.queryByText('Crear objetivo')).toBeNull();
      expect(screen.queryByText('Aún no tienes medidas')).toBeNull();
      expect(screen.queryByText('Aún no tienes un objetivo con fecha')).toBeNull();
      expect(screen.queryByText('Registrar medida')).toBeNull();

      mockListMeasurements.mockResolvedValue([]);
      mockGetProgress.mockResolvedValue(emptySeries);
      mockListGoals.mockResolvedValue([]);
      fireEvent.press(screen.getByText('Reintentar'));

      expect(await screen.findByText('Aún no tienes medidas')).toBeOnTheScreen();
      expect(screen.getByText('Crear objetivo')).toBeOnTheScreen();
      expect(mockListGoals).toHaveBeenCalledTimes(2);
    });

    it('says to check the connection when offline', async () => {
      mockListMeasurements.mockRejectedValue(offline());
      mockGetProgress.mockRejectedValue(offline());
      mockListGoals.mockRejectedValue(offline());

      render(<Progress />);

      expect(await screen.findByText('Sin conexión')).toBeOnTheScreen();
      expect(screen.getByText('Comprueba tu conexión a internet y pulsa Reintentar.')).toBeOnTheScreen();
    });

    it('keeps the rest usable when only the goals fail, without «Crear objetivo» (C12)', async () => {
      mockListGoals.mockRejectedValue(serverDown());

      render(<Progress />);

      expect(await screen.findByText('No hemos podido cargar tu objetivo')).toBeOnTheScreen();
      expect(screen.queryByText('Crear objetivo')).toBeNull();
      expect(screen.queryByText('Aún no tienes un objetivo con fecha')).toBeNull();
      // The measurements did load: their empty copy and action stay.
      expect(screen.getByText('Aún no tienes medidas')).toBeOnTheScreen();
      expect(screen.getByText('Registrar medida')).toBeOnTheScreen();

      mockListGoals.mockResolvedValue([]);
      fireEvent.press(screen.getByText('Reintentar'));

      expect(await screen.findByText('Crear objetivo')).toBeOnTheScreen();
    });

    it('does not claim there are no measurements when they fail to load (C12)', async () => {
      mockListMeasurements.mockRejectedValue(serverDown());

      render(<Progress />);

      expect(await screen.findByText('No hemos podido cargar tus medidas')).toBeOnTheScreen();
      expect(screen.queryByText('Aún no tienes medidas')).toBeNull();
    });

    it('has a single primary action: «Crear objetivo» is secondary (C21)', async () => {
      render(<Progress />);

      await screen.findByText('Crear objetivo');
      const primary = screen.getByRole('button', { name: 'Registrar medida' });
      const create = screen.getByRole('button', { name: 'Crear objetivo' });
      const background = (node: typeof primary) => StyleSheet.flatten(node.props.style)?.backgroundColor;
      expect(background(create)).not.toEqual(background(primary));
    });
  });

  describe('sport figure (C18)', () => {
    const compliance = { streak: 0, week: [], weeks: [], workouts_done: 6, has_data: true };

    it('names the athlete sport next to the sessions done', async () => {
      mockLoadSportName.mockResolvedValue('Pádel');
      mockGetProgress.mockResolvedValue({ ...emptySeries, compliance });

      render(<Progress />);

      expect(await screen.findByText('Pádel · últimas 8 semanas')).toBeOnTheScreen();
      expect(screen.getByText('6 sesiones')).toBeOnTheScreen();
    });

    it('falls back to a generic label without a sport', async () => {
      mockGetProgress.mockResolvedValue({ ...emptySeries, compliance });

      render(<Progress />);

      expect(await screen.findByText('Entrenos · últimas 8 semanas')).toBeOnTheScreen();
    });
  });

  it('is a root tab: the common header without «back», also while loading (C19)', async () => {
    mockListMeasurements.mockReturnValue(new Promise(() => {}));
    render(<Progress />);

    expect(screen.getByRole('header', { name: 'Progreso' })).toBeOnTheScreen();
    expect(screen.queryByRole('button', { name: 'Atrás' })).toBeNull();
  });

  it('keeps the header without «back» once loaded', async () => {
    render(<Progress />);

    expect(await screen.findByText('Aún no tienes medidas')).toBeOnTheScreen();
    expect(screen.getByRole('header', { name: 'Progreso' })).toBeOnTheScreen();
    expect(screen.queryByRole('button', { name: 'Atrás' })).toBeNull();
  });

  it('shows the empty state and still offers to register a measurement', async () => {
    render(<Progress />);

    expect(await screen.findByText('Aún no tienes medidas')).toBeOnTheScreen();
    expect(screen.getByText('Registrar medida')).toBeOnTheScreen();
    expect(screen.getByText('Aún no tienes un objetivo con fecha')).toBeOnTheScreen();
  });

  it('shows the current weight, the delta since the last measurement and the goal countdown', async () => {
    mockListMeasurements.mockResolvedValue([
      { id: 'm0', date: '2026-10-01', weight: 79.6, body_fat_pct: null, measurements: null, photo_url: null },
      { id: 'm1', date: '2026-10-25', weight: 78.4, body_fat_pct: null, measurements: null, photo_url: null },
    ]);
    mockGetProgress.mockResolvedValue(weightSeries);
    mockListGoals.mockResolvedValue([goal]);

    render(<Progress />);

    expect(await screen.findByText('78,4\u00a0kg')).toBeOnTheScreen();
    expect(screen.getByText('-1,2 kg desde la última medida')).toBeOnTheScreen();
    expect(screen.getByText('Última medida: domingo 25 de octubre')).toBeOnTheScreen();
    expect(screen.getByText('Media maratón')).toBeOnTheScreen();
    expect(screen.getByText('Quedan 6 semanas')).toBeOnTheScreen();
    expect(screen.getByText('Tienes margen suficiente para prepararla.')).toBeOnTheScreen();
    // The chart exposes its data as text for screen readers.
    expect(screen.getByLabelText(/^Peso: 2 medidas/)).toBeOnTheScreen();
  });

  it('ignores a past goal and uses the singular countdown in the last week', async () => {
    mockGetProgress.mockResolvedValue(weightSeries);
    mockListGoals.mockResolvedValue([
      { ...goal, id: 'past', target_date: inDays(-10) },
      { ...goal, id: 'soon', event_type: '10k', target_date: inDays(7), viability: { ...goal.viability, weeks_available: 1 } },
    ]);

    render(<Progress />);

    expect(await screen.findByText('10 km')).toBeOnTheScreen();
    expect(screen.getByText('Queda 1 semana')).toBeOnTheScreen();
    expect(screen.queryByText('Media maratón')).toBeNull();
  });

  it('asks the range to the API and re-queries when it changes', async () => {
    render(<Progress />);
    await screen.findByText('Aún no tienes medidas');

    fireEvent.press(screen.getByText('4 semanas'));

    expect(mockGetProgress).toHaveBeenLastCalledWith({
      from: expect.stringMatching(/^\d{4}-\d{2}-\d{2}$/),
    });
    expect(mockGetProgress).toHaveBeenCalledTimes(2);
  });

  it('registers a measurement from the sheet and reloads', async () => {
    render(<Progress />);
    await screen.findByText('Aún no tienes medidas');

    fireEvent.press(screen.getByText('Registrar medida'));
    fireEvent.changeText(screen.getByLabelText('Peso, kg'), '78,4');
    fireEvent.press(screen.getByText('Guardar medida'));

    expect(mockCreateMeasurement).toHaveBeenCalledWith({
      date: expect.stringMatching(/^\d{4}-\d{2}-\d{2}$/),
      weight: 78.4,
    });
    await waitFor(() => expect(mockListMeasurements).toHaveBeenCalledTimes(2));
  });

  it('shows the saved measurement even if the reload after saving fails', async () => {
    const today = new Date();
    const pad = (n: number) => String(n).padStart(2, '0');
    const date = `${today.getFullYear()}-${pad(today.getMonth() + 1)}-${pad(today.getDate())}`;
    mockCreateMeasurement.mockResolvedValue({
      id: 'm1',
      date,
      weight: 78.4,
      body_fat_pct: null,
      measurements: null,
      photo_url: null,
    });
    render(<Progress />);
    await screen.findByText('Aún no tienes medidas');
    mockListMeasurements.mockRejectedValue(new ApiError(0, 'offline', 'offline'));

    fireEvent.press(screen.getByText('Registrar medida'));
    fireEvent.changeText(screen.getByLabelText('Peso, kg'), '78,4');
    fireEvent.press(screen.getByText('Guardar medida'));

    // Saved: the sheet closes and the new weight is on screen, not a save error.
    expect(await screen.findByText('78,4\u00a0kg')).toBeOnTheScreen();
    expect(screen.queryByText('Guardar medida')).toBeNull();
    expect(mockCreateMeasurement).toHaveBeenCalledTimes(1);
  });

  it('keeps the kg unit glued to the current weight (NUTRI-072)', async () => {
    mockListMeasurements.mockResolvedValue([{ id: 'm1', date: '2026-10-25', weight: 78.4, body_fat_pct: null, measurements: null, photo_url: null }]);
    mockGetProgress.mockResolvedValue(weightSeries);

    render(<Progress />);

    // The raw string: the default matcher would accept a breakable space.
    expect(await screen.findByText(/78,4/)).toHaveTextContent(/^78,4\u00a0kg$/, { normalizer: (text) => text });
  });

  it('caps the measurement sheet, which web renders outside the root column (NUTRI-072)', async () => {
    render(<Progress />);
    await screen.findByText('Aún no tienes medidas');

    fireEvent.press(screen.getByText('Registrar medida'));

    let node = screen.getByLabelText('Peso, kg').parent;
    while (node && StyleSheet.flatten(node.props.style)?.maxWidth === undefined) node = node.parent;
    expect(StyleSheet.flatten(node?.props.style)).toMatchObject({ maxWidth: AppMaxWidth, alignSelf: 'center' });
  });

  describe('measurement sheet and sections (NUTRI-113)', () => {
    afterEach(() => jest.restoreAllMocks());

    it('opens the shared sheet: header, «Cerrar» veil and the weight stepper (C13)', async () => {
      render(<Progress />);
      await screen.findByText('Aún no tienes medidas');

      fireEvent.press(screen.getByText('Registrar medida'));

      expect(screen.getByRole('header', { name: 'Registrar medida' })).toBeOnTheScreen();
      expect(screen.UNSAFE_getByType(Modal).props.animationType).toBe('none');
      expect(screen.getByTestId('measure-sheet').props.entering).toBeDefined();
      fireEvent.changeText(screen.getByLabelText('Peso, kg'), '78');
      fireEvent.press(screen.getByRole('button', { name: 'Sumar 0,1 kg' }));
      expect(screen.getByLabelText('Peso, kg').props.value).toBe('78,1');
      fireEvent.press(screen.getByRole('button', { name: 'Cerrar' }));
      expect(screen.queryByText('Guardar medida')).toBeNull();
    });

    it('opens the sheet without motion under Reduce Motion (C13)', async () => {
      jest.spyOn(Reanimated, 'useReducedMotion').mockReturnValue(true);
      render(<Progress />);
      await screen.findByText('Aún no tienes medidas');

      fireEvent.press(screen.getByText('Registrar medida'));

      expect(screen.getByTestId('measure-sheet').props.entering).toBeUndefined();
      expect(screen.getByTestId('sheet-overlay').props.entering).toBeUndefined();
    });

    it('keeps the 8-week compliance above and apart from the range, which only scopes the charts (C15)', async () => {
      mockGetProgress.mockResolvedValue({
        ...emptySeries,
        compliance: { streak: 0, week: [], weeks: [], workouts_done: 21, has_data: true },
      });
      render(<Progress />);

      const complianceHeader = await screen.findByRole('header', { name: 'Últimas 8 semanas' });
      const chartsHeader = screen.getByRole('header', { name: 'Evolución' });
      const titles = screen.getAllByRole('header').map((node) => node.props.children);
      expect(titles.indexOf('Últimas 8 semanas')).toBeLessThan(titles.indexOf('Evolución'));
      expect(complianceHeader).toBeOnTheScreen();
      expect(chartsHeader).toBeOnTheScreen();

      // The compliance does not blink nor change while the charts reload.
      mockGetProgress.mockReturnValue(new Promise(() => {}));
      fireEvent.press(screen.getByText('4 semanas'));
      expect(screen.getByText('21 en las últimas 8 semanas')).toBeOnTheScreen();
    });
  });

  describe('compliance (NUTRI-025)', () => {
    const week = (start: string, percent: number | null, done: number, planned: number) => ({
      week_start: start, planned_days: percent === null ? 0 : 5, fulfilled_days: 0, percent,
      workouts_planned: planned, workouts_done: done,
    });

    it('shows the weekly bars (dash when nothing was planned) and the workouts done', async () => {
      mockGetProgress.mockResolvedValue({
        ...emptySeries,
        compliance: {
          streak: 2, week: [],
          weeks: [week('2026-10-26', 80, 3, 3), week('2026-11-02', null, 0, 0)],
          workouts_done: 21, has_data: true,
        },
      });

      render(<Progress />);

      expect(await screen.findByText('Cumplimiento semanal')).toBeOnTheScreen();
      // C14: each bar says its week and «Sin plan» replaces the bare dash.
      expect(screen.getByText('80 %')).toBeOnTheScreen();
      expect(screen.getByText('Sin plan')).toBeOnTheScreen();
      expect(screen.getAllByText('26 de octubre').length).toBeGreaterThan(0);
      expect(screen.getByLabelText(/Semana del 26 de octubre: 80 %/)).toBeOnTheScreen();
      expect(screen.getByLabelText(/Semana del 2 de noviembre: sin plan/)).toBeOnTheScreen();
      expect(screen.getByText('21 en las últimas 8 semanas')).toBeOnTheScreen();
      expect(screen.getByText('3 de 3 entrenos')).toBeOnTheScreen();
    });

    it('refreshes on focus and keeps the last data when the refresh fails', async () => {
      const withDone = (workouts_done: number) => ({
        ...emptySeries,
        compliance: { streak: 1, week: [], weeks: [week('2026-11-02', 80, 1, 3)], workouts_done, has_data: true },
      });
      mockGetProgress.mockResolvedValueOnce(withDone(4)).mockResolvedValueOnce(withDone(5));
      render(<Progress />);
      expect(await screen.findByText('4 en las últimas 8 semanas')).toBeOnTheScreen();

      await act(async () => mockRefocus());
      expect(screen.getByText('5 en las últimas 8 semanas')).toBeOnTheScreen();

      mockGetProgress.mockRejectedValueOnce(new Error('offline'));
      await act(async () => mockRefocus());
      expect(screen.getByText('5 en las últimas 8 semanas')).toBeOnTheScreen();
    });

    it('does not claim there is no data when the request fails', async () => {
      mockGetProgress.mockRejectedValue(new Error('offline'));

      render(<Progress />);

      await screen.findByText('Registrar medida');
      expect(screen.queryByText('Aún no hay cumplimiento que mostrar')).toBeNull();
    });

    it('shows an empty-state copy when has_data is false', async () => {
      mockGetProgress.mockResolvedValue({
        ...emptySeries,
        compliance: { streak: 0, week: [], weeks: [], workouts_done: 0, has_data: false },
      });

      render(<Progress />);

      expect(await screen.findByText('Aún no hay cumplimiento que mostrar')).toBeOnTheScreen();
      expect(screen.queryByText('Cumplimiento semanal')).toBeNull();
    });
  });

  it('shows the current phase on the goal card and opens the goal screen', async () => {
    mockListGoals.mockResolvedValue([goal]);

    render(<Progress />);

    expect(await screen.findByText('Ahora: Fase de construcción')).toBeOnTheScreen();
    // The card's own texts (date, weeks, phase, warning) must reach screen
    // readers, so no label may replace them.
    const card = screen.getByHintText('Ver o cambiar el objetivo');
    expect(card.props.accessibilityLabel).toBeUndefined();
    fireEvent.press(card);
    expect(mockPush).toHaveBeenCalledWith('/(app)/goal');
  });

  it('hides the phase when the goal has none', async () => {
    mockListGoals.mockResolvedValue([{ ...goal, current_phase: null }]);

    render(<Progress />);

    await screen.findByText('Media maratón');
    expect(screen.queryByText(/^Ahora:/)).toBeNull();
  });

  it('offers to create a goal from the empty state', async () => {
    render(<Progress />);

    fireEvent.press(await screen.findByText('Crear objetivo'));
    expect(mockPush).toHaveBeenCalledWith('/(app)/goal');
  });
});
