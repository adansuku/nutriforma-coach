import React from 'react';
import { act, fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import { StyleSheet } from 'react-native';
import * as Reanimated from 'react-native-reanimated';
import Hoy from '@/app/(app)/plan';
import * as checkinsApi from '@/api/checkins';
import * as measurementsApi from '@/api/measurements';
import * as messagesApi from '@/api/messages';
import * as noticesApi from '@/api/notices';
import * as plansApi from '@/api/plans';
import { ApiError } from '@/api/client';
import { ProgressRing } from '@/components/ui/progress-ring';
import { Colors } from '@/constants/theme';
import { hapticSuccess } from '@/lib/haptics';

const mockPush = jest.fn();
let mockParams: Record<string, string> = {};
// Focus callbacks of the mounted screen, so a test can come back to Hoy.
const mockFocusCallbacks = new Set<() => void>();
const refocus = () => act(async () => mockFocusCallbacks.forEach((callback) => callback()));

jest.mock('expo-router', () => ({
  useRouter: () => ({ push: mockPush }),
  useLocalSearchParams: () => mockParams,
  useFocusEffect: (callback: () => void) =>
    jest.requireActual('react').useEffect(() => {
      mockFocusCallbacks.add(callback);
      callback();
      return () => {
        mockFocusCallbacks.delete(callback);
      };
    }, [callback]),
}));
jest.mock('@/lib/haptics', () => ({ hapticLight: jest.fn(), hapticSuccess: jest.fn() }));
let mockUser: Record<string, unknown> = { name: 'Ada' };
jest.mock('@/auth/context', () => ({ useAuth: () => ({ user: mockUser }) }));
jest.mock('@/api/plans');
jest.mock('@/api/checkins');
jest.mock('@/api/measurements');
jest.mock('@/api/notices');
jest.mock('@/api/messages');

const mockLatestTrainingPlan = plansApi.latestTrainingPlan as jest.Mock;
const mockLatestNutritionPlan = plansApi.latestNutritionPlan as jest.Mock;
const mockGenerateTrainingPlan = plansApi.generateTrainingPlan as jest.Mock;
const mockGenerateNutritionPlan = plansApi.generateNutritionPlan as jest.Mock;
const mockListCheckins = checkinsApi.listCheckins as jest.Mock;
const mockGetProgress = measurementsApi.getProgress as jest.Mock;
const mockListNotices = noticesApi.listNotices as jest.Mock;
const mockGetConversation = messagesApi.getConversation as jest.Mock;

// Fixed calendar (NUTRI-023): the plan starts on Monday 2026-10-19 and today
// is Wednesday 2026-10-21, so the backend answers today_day = 3. Only Date is
// faked; real timers keep the async queries working.
const WEDNESDAY = new Date(2026, 9, 21, 10, 0);
const iso = (date: Date) =>
  `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}-${String(date.getDate()).padStart(2, '0')}`;
const dateOfDay = (day: number) => `2026-10-${String(18 + day).padStart(2, '0')}`;

const trainingDays = (sessions: Record<number, string>) =>
  Array.from({ length: 7 }, (_, index) => ({
    day: index + 1,
    date: dateOfDay(index + 1),
    rest: !sessions[index + 1],
    session_id: sessions[index + 1] ?? null,
  }));

const calendar = { starts_on: '2026-10-19', ends_on: '2026-10-25', today_day: 3, period: 'current' };

const trainingPlan = {
  id: 't1',
  ...calendar,
  week: 1,
  status: 'active',
  days: trainingDays({ 1: 's1', 3: 's2' }),
  sessions: [
    { id: 's1', day: 1, date: dateOfDay(1), type: 'strength', duration_minutes: 45, exercises: [] },
    { id: 's2', day: 3, date: dateOfDay(3), type: 'run', duration_minutes: 45, exercises: [] },
  ],
};

const nutritionPlan = {
  id: 'n1',
  ...calendar,
  week: 1,
  target_kcal: 2_340,
  protein: 150,
  carbs: 240,
  fat: 70,
  days: Array.from({ length: 7 }, (_, index) => ({ day: index + 1, date: dateOfDay(index + 1) })),
  // Deliberately out of order: the screen sorts by time.
  meals: [
    {
      id: 'm2',
      day: 3,
      date: dateOfDay(3),
      time: '21:00',
      type: 'dinner',
      recipe: { id: 'r2', name: 'Salmón con verduras', kcal: 650, tags: [], image_url: 'https://x.test/s.jpg' },
    },
    {
      id: 'm1',
      day: 3,
      date: dateOfDay(3),
      time: '14:00',
      type: 'lunch',
      recipe: { id: 'r1', name: 'Ensalada de pollo', kcal: 850, tags: [], image_url: null },
    },
    {
      id: 'm3',
      day: 3,
      date: dateOfDay(3),
      time: '08:00',
      type: 'breakfast',
      recipe: { id: 'r3', name: 'Tostadas con tomate', kcal: 400, tags: [], image_url: null },
    },
    {
      id: 'm0',
      day: 1,
      date: dateOfDay(1),
      time: '08:00',
      type: 'breakfast',
      recipe: { id: 'r0', name: 'Desayuno del día 1', kcal: 400, tags: [], image_url: null },
    },
  ],
};

const restDayPlan = {
  ...trainingPlan,
  days: trainingDays({ 1: 's1' }),
  sessions: [trainingPlan.sessions[0]],
};

const outsideWeek = (period: 'finished' | 'upcoming', startsOn = calendar.starts_on) => ({
  starts_on: startsOn,
  today_day: null,
  period,
});

// The ring shows the consumed kcal and the target on two lines.
function ringText() {
  const { label, sublabel } = screen.UNSAFE_getByType(ProgressRing).props;
  return `${label} ${sublabel}`;
}

describe('Hoy screen', () => {
  beforeAll(() => {
    jest.useFakeTimers({
      now: WEDNESDAY,
      doNotFake: [
        'nextTick',
        'setImmediate',
        'clearImmediate',
        'setInterval',
        'clearInterval',
        'setTimeout',
        'clearTimeout',
        'queueMicrotask',
        'requestAnimationFrame',
        'cancelAnimationFrame',
      ],
    });
  });

  afterAll(() => {
    jest.useRealTimers();
  });

  beforeEach(() => {
    jest.clearAllMocks();
    mockUser = { name: 'Ada' };
    mockParams = {};
    mockLatestTrainingPlan.mockResolvedValue(trainingPlan);
    mockLatestNutritionPlan.mockResolvedValue(nutritionPlan);
    mockListCheckins.mockResolvedValue([]);
    mockGetProgress.mockResolvedValue({ weight: [], adherence: [], performance: [], energy: [] });
    mockListNotices.mockResolvedValue({ notices: [], unread_count: 0 });
    mockGetConversation.mockResolvedValue({ messages: [], unread_count: 0 });
  });

  it('shows the streak and the week dots with text equivalents (NUTRI-025)', async () => {
    mockGetProgress.mockResolvedValue({
      weight: [], adherence: [], performance: [], energy: [],
      compliance: {
        streak: 5,
        week: [
          { date: '2026-10-19', status: 'fulfilled' },
          { date: '2026-10-20', status: 'missed' },
          { date: '2026-10-21', status: 'pending' },
          { date: '2026-10-22', status: 'future' },
          { date: '2026-10-23', status: 'future' },
          { date: '2026-10-24', status: 'none' },
          { date: '2026-10-25', status: 'future' },
        ],
        weeks: [], workouts_done: 0, has_data: true,
      },
    });

    render(<Hoy />);

    expect(await screen.findByText('5 días seguidos')).toBeOnTheScreen();
    expect(screen.getByLabelText(/lunes: cumplido, martes: no cumplido, miércoles: pendiente hoy/)).toBeOnTheScreen();
  });

  it('hides the streak block when there is no compliance data', async () => {
    mockGetProgress.mockResolvedValue({
      weight: [], adherence: [], performance: [], energy: [],
      compliance: { streak: 0, week: [], weeks: [], workouts_done: 0, has_data: false },
    });

    render(<Hoy />);

    await screen.findByText('Hola, Ada');
    expect(screen.queryByText('Tu racha')).toBeNull();
  });

  it('shows the workout and the meals of the real day (Wednesday = day 3)', async () => {
    render(<Hoy />);

    expect(await screen.findByText('Hola, Ada')).toBeOnTheScreen();
    expect(screen.getByText('miércoles 21 de octubre')).toBeOnTheScreen();
    expect(screen.getAllByText('Entreno de hoy').length).toBeGreaterThan(0);
    // Card title and «Tu día» detail.
    expect(screen.getAllByText('Carrera')).toHaveLength(2);
    expect(screen.getByText('45 min')).toBeOnTheScreen();

    expect(screen.getAllByText('Ensalada de pollo').length).toBeGreaterThan(0);
    expect(screen.getAllByText('Salmón con verduras').length).toBeGreaterThan(0);
    expect(screen.queryByText('Desayuno del día 1')).toBeNull();

    expect(ringText()).toBe('1 900 / 2 340');
  });

  it('titles the workout with the session name (NUTRI-107)', async () => {
    mockLatestTrainingPlan.mockResolvedValue({
      ...trainingPlan,
      sessions: trainingPlan.sessions.map((item) =>
        item.id === 's2' ? { ...item, name: 'Rodaje largo' } : item,
      ),
    });

    render(<Hoy />);

    expect(await screen.findByLabelText('Entreno de hoy, Rodaje largo, pendiente')).toBeOnTheScreen();
    expect(screen.getAllByText('Rodaje largo')).toHaveLength(2);
    expect(screen.queryByText('Carrera')).toBeNull();
  });

  it('lists the day by meal time with the hour visible', async () => {
    render(<Hoy />);

    await screen.findByText('Hola, Ada');
    const steps = ['Desayuno · 8:00', 'Comida · 14:00', 'Cena · 21:00'];
    for (const label of steps) expect(screen.getAllByText(label).length).toBeGreaterThan(0);

    const labels = screen
      .getAllByLabelText(/, pendiente$/)
      .map((node) => node.props.accessibilityLabel as string);
    expect(labels).toEqual([
      'Entreno de hoy, Carrera, pendiente',
      'Desayuno · 8:00, Tostadas con tomate, pendiente',
      'Comida · 14:00, Ensalada de pollo, pendiente',
      'Cena · 21:00, Salmón con verduras, pendiente',
    ]);
  });

  it('opens the workout detail of the session', async () => {
    render(<Hoy />);

    fireEvent.press(await screen.findByText('Empezar entreno'));

    expect(mockPush).toHaveBeenCalledWith({
      pathname: '/(app)/training/[id]',
      params: { id: 't1', sessionId: 's2' },
    });
  });

  it('shows an error when generating the plan fails', async () => {
    mockLatestTrainingPlan.mockResolvedValue(null);
    mockLatestNutritionPlan.mockResolvedValue(null);
    mockGenerateTrainingPlan.mockRejectedValue(new Error('boom'));
    mockGenerateNutritionPlan.mockResolvedValue(nutritionPlan);

    render(<Hoy />);

    fireEvent.press(await screen.findByText('Generar mi plan'));

    expect(
      await screen.findByText('No pudimos generar el plan. Inténtalo de nuevo.'),
    ).toBeOnTheScreen();
  });

  it('shows an explicit rest day without a workout button', async () => {
    mockLatestTrainingPlan.mockResolvedValue(restDayPlan);

    render(<Hoy />);

    expect(await screen.findByText('Hoy toca descanso')).toBeOnTheScreen();
    expect(screen.getByText('Descanso')).toBeOnTheScreen();
    expect(screen.queryByText('Empezar entreno')).toBeNull();
    // Meals of the day still show on a rest day.
    expect(screen.getAllByText('Desayuno · 8:00').length).toBeGreaterThan(0);
  });

  it('shows the finished week as a check-in card and no old days', async () => {
    mockLatestTrainingPlan.mockResolvedValue({ ...trainingPlan, ...outsideWeek('finished') });
    mockLatestNutritionPlan.mockResolvedValue({ ...nutritionPlan, ...outsideWeek('finished') });

    render(<Hoy />);

    expect(await screen.findByText('Tu semana ha terminado, haz el check-in')).toBeOnTheScreen();
    expect(screen.queryByText('Empezar entreno')).toBeNull();
    expect(screen.queryByText('Hoy toca descanso')).toBeNull();
    expect(screen.queryByText('Tu día')).toBeNull();
    expect(screen.queryByText('Ensalada de pollo')).toBeNull();
    expect(screen.queryByText('Desayuno del día 1')).toBeNull();
    expect(screen.queryByText('Calorías')).toBeNull();

    fireEvent.press(screen.getByText('Hacer check-in'));
    expect(mockPush).toHaveBeenCalledWith('/(app)/checkin');
  });

  it('announces when the plan starts if the week is still to come', async () => {
    mockLatestTrainingPlan.mockResolvedValue({ ...trainingPlan, ...outsideWeek('upcoming', '2026-10-26') });
    mockLatestNutritionPlan.mockResolvedValue({ ...nutritionPlan, ...outsideWeek('upcoming', '2026-10-26') });

    render(<Hoy />);

    expect(await screen.findByText('Tu plan empieza el lunes 26 de octubre')).toBeOnTheScreen();
    expect(screen.queryByText('Empezar entreno')).toBeNull();
    expect(screen.queryByText('Tu día')).toBeNull();
  });

  it('shows the empty state and generates the plan', async () => {
    mockLatestTrainingPlan.mockResolvedValue(null);
    mockLatestNutritionPlan.mockResolvedValue(null);
    mockGenerateTrainingPlan.mockResolvedValue(trainingPlan);
    mockGenerateNutritionPlan.mockResolvedValue(nutritionPlan);

    render(<Hoy />);

    expect(await screen.findByText('Aún no tienes plan')).toBeOnTheScreen();
    fireEvent.press(screen.getByText('Generar mi plan'));

    await waitFor(() => expect(screen.getAllByText('Entreno de hoy').length).toBeGreaterThan(0));
    expect(mockGenerateTrainingPlan).toHaveBeenCalled();
    expect(mockGenerateNutritionPlan).toHaveBeenCalled();
  });

  it('shows the streak block of the plan just generated (NUTRI-025)', async () => {
    const series = { weight: [], adherence: [], performance: [], energy: [] };
    mockLatestTrainingPlan.mockResolvedValue(null);
    mockLatestNutritionPlan.mockResolvedValue(null);
    mockGenerateTrainingPlan.mockResolvedValue(trainingPlan);
    mockGenerateNutritionPlan.mockResolvedValue(nutritionPlan);
    mockGetProgress
      .mockResolvedValueOnce({ ...series, compliance: { streak: 0, week: [], weeks: [], workouts_done: 0, has_data: false } })
      .mockResolvedValue({
        ...series,
        compliance: {
          streak: 0, week: [{ date: '2026-10-21', status: 'pending' }], weeks: [], workouts_done: 0, has_data: true,
        },
      });

    render(<Hoy />);
    fireEvent.press(await screen.findByText('Generar mi plan'));

    expect(await screen.findByText('Tu racha')).toBeOnTheScreen();
  });

  it('warns when some meals were left without a compatible recipe (NUTRI-067)', async () => {
    mockLatestTrainingPlan.mockResolvedValue(null);
    mockLatestNutritionPlan.mockResolvedValue(null);
    mockGenerateTrainingPlan.mockResolvedValue(trainingPlan);
    mockGenerateNutritionPlan.mockResolvedValue({
      ...nutritionPlan,
      unfilled_meals: [{ day: 3, type: 'snack' }],
    });

    render(<Hoy />);
    fireEvent.press(await screen.findByText('Generar mi plan'));

    expect(await screen.findByText('Faltan algunas comidas')).toBeOnTheScreen();
    expect(
      screen.getByText(
        'Algunas comidas se han quedado sin receta compatible con tu dieta y alergias. Revisa tus preferencias o contacta con soporte.',
      ),
    ).toBeOnTheScreen();
  });

  it('warns on landing from onboarding when its generation left meals unfilled', async () => {
    mockParams = { unfilled: '1' };

    render(<Hoy />);

    expect(await screen.findByText('Faltan algunas comidas')).toBeOnTheScreen();
  });

  it('shows no warning when every meal got a recipe', async () => {
    mockLatestTrainingPlan.mockResolvedValue(null);
    mockLatestNutritionPlan.mockResolvedValue(null);
    mockGenerateTrainingPlan.mockResolvedValue(trainingPlan);
    mockGenerateNutritionPlan.mockResolvedValue({ ...nutritionPlan, unfilled_meals: [] });

    render(<Hoy />);
    fireEvent.press(await screen.findByText('Generar mi plan'));

    await waitFor(() => expect(screen.getAllByText('Entreno de hoy').length).toBeGreaterThan(0));
    expect(screen.queryByText('Faltan algunas comidas')).toBeNull();
  });

  it('shows the check-in card when the last one is a week old', async () => {
    mockListCheckins.mockResolvedValue([{ id: 'c1', date: '2026-10-14' }]);

    render(<Hoy />);

    expect(await screen.findByText('Tu check-in de la semana')).toBeOnTheScreen();
    expect(screen.getByText('Hacer check-in')).toBeOnTheScreen();
  });

  it('hides the check-in card when it was done today', async () => {
    mockListCheckins.mockResolvedValue([{ id: 'c1', date: iso(WEDNESDAY) }]);

    render(<Hoy />);

    await screen.findByText('Hola, Ada');
    expect(screen.queryByText('Tu check-in de la semana')).toBeNull();
  });

  it('shows what is done today and the consumed kcal (NUTRI-024)', async () => {
    mockLatestTrainingPlan.mockResolvedValue({
      ...trainingPlan,
      sessions: trainingPlan.sessions.map((item) =>
        item.id === 's2' ? { ...item, completed: true, completed_at: '2026-12-16T10:00:00Z' } : item,
      ),
    });
    mockLatestNutritionPlan.mockResolvedValue({
      ...nutritionPlan,
      meals: nutritionPlan.meals.map((meal) =>
        meal.id === 'm1' ? { ...meal, completed: true, completed_at: '2026-12-16T10:00:00Z' } : meal,
      ),
      intake_by_day: [
        {
          day: 3,
          consumed: { kcal: 850, protein: 45, carbs: 80, fat: 25 },
          target: { kcal: 2_340, protein: 150, carbs: 240, fat: 70 },
        },
      ],
    });

    render(<Hoy />);

    expect(await screen.findByText('Entreno completado')).toBeOnTheScreen();
    expect(screen.getByText('Ver entreno')).toBeOnTheScreen();
    expect(screen.queryByText('Empezar entreno')).toBeNull();

    expect(ringText()).toBe('850 / 2 340');
    expect(screen.getByLabelText('850 de 2 340 kcal consumidas')).toBeOnTheScreen();
    expect(screen.getByText('Consumidas · kcal')).toBeOnTheScreen();

    expect(screen.getByLabelText('Entreno de hoy, Carrera, hecho')).toBeOnTheScreen();
    expect(screen.getByLabelText('Comida · 14:00, Ensalada de pollo, hecho')).toBeOnTheScreen();
    expect(screen.getByLabelText('Cena · 21:00, Salmón con verduras, pendiente')).toBeOnTheScreen();
  });

  describe('feedback of what was marked done in the details (NUTRI-113, B15)', () => {
    const intake = (kcal: number) => [
      {
        day: 3,
        consumed: { kcal, protein: 0, carbs: 0, fat: 0 },
        target: { kcal: 2_340, protein: 150, carbs: 240, fat: 70 },
      },
    ];
    const withDone = (mealIds: string[], sessionDone = false) => {
      mockLatestTrainingPlan.mockResolvedValue({
        ...trainingPlan,
        sessions: trainingPlan.sessions.map((item) => (item.id === 's2' ? { ...item, completed: sessionDone } : item)),
      });
      mockLatestNutritionPlan.mockResolvedValue({
        ...nutritionPlan,
        meals: nutritionPlan.meals.map((meal) => ({ ...meal, completed: mealIds.includes(meal.id) })),
        intake_by_day: intake(mealIds.length * 500),
      });
    };
    const streak = (count: number) =>
      mockGetProgress.mockResolvedValue({
        weight: [], adherence: [], performance: [], energy: [],
        compliance: { streak: count, week: [], weeks: [], workouts_done: 0, has_data: true },
      });

    afterEach(() => jest.restoreAllMocks());

    it('gives no feedback on the first load and pops what turned done since', async () => {
      withDone([]);
      render(<Hoy />);
      expect(await screen.findByLabelText('Comida · 14:00, Ensalada de pollo, pendiente')).toBeOnTheScreen();
      // B11: the pending dot is the `control` tone (3:1), not the faint track.
      const dot = StyleSheet.flatten(screen.getAllByTestId('step-pending')[0].props.style);
      expect(dot.backgroundColor).toBe(Colors.light.control);
      expect(screen.queryByTestId('step-just-done')).toBeNull();

      withDone(['m1']);
      await refocus();

      expect(screen.getByLabelText('Comida · 14:00, Ensalada de pollo, hecho')).toBeOnTheScreen();
      const popped = screen.getAllByTestId('step-just-done');
      expect(popped).toHaveLength(1);
      expect(popped[0].props.entering).toBeDefined();
      expect(screen.queryByText('¡Día completado!')).toBeNull();
      expect(hapticSuccess).not.toHaveBeenCalled();

      // Nothing new on the next visit: no pop again.
      await refocus();
      expect(screen.queryByTestId('step-just-done')).toBeNull();
    });

    it('celebrates the day when its last item turns done', async () => {
      withDone(['m1', 'm3'], true);
      streak(2);
      render(<Hoy />);
      expect(await screen.findByText('2 días seguidos')).toBeOnTheScreen();
      expect(screen.getByTestId('streak-count').props.entering).toBeUndefined();

      withDone(['m1', 'm2', 'm3'], true);
      streak(3);
      await refocus();

      expect(screen.getByText('¡Día completado!')).toBeOnTheScreen();
      expect(screen.getByText('3 días seguidos')).toBeOnTheScreen();
      expect(screen.getByTestId('streak-count').props.entering).toBeDefined();
      expect(hapticSuccess).toHaveBeenCalledTimes(1);
    });

    it('still says so under Reduce Motion, without any animation', async () => {
      jest.spyOn(Reanimated, 'useReducedMotion').mockReturnValue(true);
      withDone(['m1', 'm3'], true);
      streak(2);
      render(<Hoy />);
      await screen.findByText('2 días seguidos');

      withDone(['m1', 'm2', 'm3'], true);
      streak(3);
      await refocus();

      expect(screen.getByText('¡Día completado!')).toBeOnTheScreen();
      expect(screen.getByTestId('step-just-done').props.entering).toBeUndefined();
      expect(screen.getByTestId('streak-count').props.entering).toBeUndefined();
      expect(screen.UNSAFE_getByType(ProgressRing).props.value).toBeCloseTo(1_500 / 2_340);
    });
  });

  it('keeps the planned kcal when the payload has no intake yet', async () => {
    render(<Hoy />);

    await waitFor(() => expect(ringText()).toBe('1 900 / 2 340'));
    expect(screen.getByText('Planificado · kcal')).toBeOnTheScreen();
    expect(screen.getByLabelText('Entreno de hoy, Carrera, pendiente')).toBeOnTheScreen();
  });

  describe('navigation from Hoy (NUTRI-111)', () => {
    it('shows the unread counters of notices and messages from the API', async () => {
      mockUser = { name: 'Ada', coach: { id: 'cc1', coach_name: 'Marta', organization_name: 'M', since: null } };
      mockListNotices.mockResolvedValue({ notices: [], unread_count: 3 });
      mockGetConversation.mockResolvedValue({ messages: [], unread_count: 2 });

      render(<Hoy />);

      fireEvent.press(await screen.findByRole('button', { name: 'Avisos, 3 sin leer' }));
      expect(mockPush).toHaveBeenCalledWith('/(app)/notices');
      fireEvent.press(screen.getByRole('button', { name: 'Mensajes con tu entrenador, 2 sin leer' }));
      expect(mockPush).toHaveBeenCalledWith('/(app)/messages');
    });

    it('has no messages entry without a coach and does not ask for the conversation', async () => {
      mockUser = { name: 'Ada' };
      mockListNotices.mockResolvedValue({ notices: [], unread_count: 0 });

      render(<Hoy />);

      fireEvent.press(await screen.findByRole('button', { name: 'Avisos' }));
      expect(mockPush).toHaveBeenCalledWith('/(app)/notices');
      expect(screen.queryByRole('button', { name: /^Mensajes con tu entrenador/ })).toBeNull();
      expect(mockGetConversation).not.toHaveBeenCalled();
    });

    it('shows the messages entry without a badge when the conversation fails to load', async () => {
      mockUser = { name: 'Ada', coach: { id: 'cc1', coach_name: 'Marta', organization_name: 'M', since: null } };
      mockGetConversation.mockRejectedValue(new Error('offline'));

      render(<Hoy />);

      expect(await screen.findByRole('button', { name: 'Mensajes con tu entrenador' })).toBeOnTheScreen();
      expect(screen.queryByTestId('messages-badge')).toBeNull();
    });

    it('shows «Ver comidas» on the calories card and opens the meals (B5)', async () => {
      render(<Hoy />);

      expect(await screen.findByText('Ver comidas')).toBeOnTheScreen();
      // B6: the card is one button, so it says the ring's numbers too.
      const card = screen.getByRole('button', { name: 'Calorías: 1 900 de 2 340 kcal planificadas' });
      expect(card.props.accessibilityHint).toBe('Ver comidas');
      fireEvent.press(card);

      expect(mockPush).toHaveBeenCalledWith({ pathname: '/(app)/nutrition/[id]', params: { id: 'n1' } });
    });

    it('opens the session from the workout photo, like the meal photos (B7)', async () => {
      render(<Hoy />);

      fireEvent.press(await screen.findByRole('button', { name: 'Carrera. Entreno de hoy' }));

      expect(mockPush).toHaveBeenCalledWith({
        pathname: '/(app)/training/[id]',
        params: { id: 't1', sessionId: 's2' },
      });
    });

    it('opens the session or the meals of the day from «Tu día» (B5)', async () => {
      render(<Hoy />);

      fireEvent.press(await screen.findByRole('button', { name: 'Entreno de hoy, Carrera, pendiente' }));
      expect(mockPush).toHaveBeenLastCalledWith({
        pathname: '/(app)/training/[id]',
        params: { id: 't1', sessionId: 's2' },
      });

      fireEvent.press(screen.getByRole('button', { name: 'Cena · 21:00, Salmón con verduras, pendiente' }));
      expect(mockPush).toHaveBeenLastCalledWith({
        pathname: '/(app)/nutrition/[id]',
        params: { id: 'n1', day: '3' },
      });
    });

    it('keeps the rest row static', async () => {
      mockLatestTrainingPlan.mockResolvedValue(restDayPlan);

      render(<Hoy />);

      await screen.findByText('Hoy toca descanso');
      expect(screen.getByLabelText('Descanso')).toBeOnTheScreen();
      expect(screen.queryByRole('button', { name: 'Descanso' })).toBeNull();
    });

    it('titles each card by its session when there are two (B10)', async () => {
      mockLatestTrainingPlan.mockResolvedValue({
        ...trainingPlan,
        days: trainingPlan.days.map((day) => (day.day === 3 ? { ...day, session_ids: ['s2', 's3'] } : day)),
        sessions: [...trainingPlan.sessions, { ...trainingPlan.sessions[1], id: 's3', name: 'Movilidad' }],
      });

      render(<Hoy />);

      await screen.findAllByText('Movilidad');
      const labels = screen.getAllByRole('button').map((node) => node.props.accessibilityLabel as string);
      // The photo cards: the session title alone, no repeated «Entreno de hoy» chip.
      expect(labels).toEqual(expect.arrayContaining(['Carrera', 'Movilidad']));
      expect(labels.filter((label) => label.endsWith('. Entreno de hoy'))).toEqual([]);
    });

    it('offers the next session of the week on a rest day (B54)', async () => {
      mockLatestTrainingPlan.mockResolvedValue({
        ...trainingPlan,
        days: trainingDays({ 1: 's1', 5: 's5' }),
        sessions: [
          trainingPlan.sessions[0],
          { id: 's5', day: 5, date: dateOfDay(5), type: 'strength', duration_minutes: 40, exercises: [] },
        ],
      });

      render(<Hoy />);

      expect(await screen.findByText('Próximo entreno: viernes 23 · Fuerza')).toBeOnTheScreen();
      fireEvent.press(screen.getByText('Ver próximo entreno'));
      expect(mockPush).toHaveBeenCalledWith({
        pathname: '/(app)/training/[id]',
        params: { id: 't1', sessionId: 's5' },
      });
    });

    it('offers no next session when the week has none left', async () => {
      mockLatestTrainingPlan.mockResolvedValue(restDayPlan);

      render(<Hoy />);

      await screen.findByText('Hoy toca descanso');
      expect(screen.queryByText('Ver próximo entreno')).toBeNull();
    });
  });

  describe('training refused by the engine (NUTRI-108)', () => {
    const reason = 'Aún no generamos planes automáticos de Boxeo. Tu entrenador puede prepararlo.';

    beforeEach(() => {
      mockLatestTrainingPlan.mockRejectedValue(new ApiError(404, 'not found'));
      mockLatestNutritionPlan.mockRejectedValue(new ApiError(404, 'not found'));
      mockGenerateTrainingPlan.mockRejectedValue(new ApiError(422, reason));
    });

    it('keeps the nutrition plan and shows the backend reason', async () => {
      mockGenerateNutritionPlan.mockResolvedValue({ ...nutritionPlan, unfilled_meals: [{ day: 1, type: 'snack' }] });

      render(<Hoy />);
      fireEvent.press(await screen.findByText('Generar mi plan'));

      expect(await screen.findByText(reason)).toBeOnTheScreen();
      expect(screen.getByText('Comidas de hoy')).toBeOnTheScreen();
      expect(screen.getByText('Faltan algunas comidas')).toBeOnTheScreen();
      expect(screen.queryByText('Generar mi plan')).toBeNull();
      expect(screen.queryByText('No pudimos generar el plan. Inténtalo de nuevo.')).toBeNull();
    });

    it('shows the generic error when training fails for any other reason', async () => {
      mockGenerateTrainingPlan.mockRejectedValue(new ApiError(500, 'boom'));
      mockGenerateNutritionPlan.mockResolvedValue(nutritionPlan);

      render(<Hoy />);
      fireEvent.press(await screen.findByText('Generar mi plan'));

      expect(await screen.findByText('No pudimos generar el plan. Inténtalo de nuevo.')).toBeOnTheScreen();
      expect(screen.queryByText('Sin plan de entrenamiento')).toBeNull();
      expect(screen.queryByText('boom')).toBeNull();
    });

    it('stays on the generic error when nutrition fails too', async () => {
      mockGenerateNutritionPlan.mockRejectedValue(new ApiError(500, 'boom'));

      render(<Hoy />);
      fireEvent.press(await screen.findByText('Generar mi plan'));

      expect(await screen.findByText('No pudimos generar el plan. Inténtalo de nuevo.')).toBeOnTheScreen();
      expect(screen.queryByText(reason)).toBeNull();
    });
  });

  describe('coach-managed client (NUTRI-044)', () => {
    const coach = { id: 'cc1', coach_name: 'Marta', organization_name: 'Marta Training', since: null };

    beforeEach(() => {
      mockLatestTrainingPlan.mockResolvedValue(null);
      mockLatestNutritionPlan.mockResolvedValue(null);
    });

    it('replaces the generate CTA with a waiting state', async () => {
      mockUser = { name: 'Ada', coach: { ...coach, engine_plans: false } };

      render(<Hoy />);

      expect(await screen.findByText('Tu entrenador prepara tu plan')).toBeOnTheScreen();
      expect(screen.getByText('En cuanto Marta lo tenga listo, lo verás aquí.')).toBeOnTheScreen();
      expect(screen.queryByText('Generar mi plan')).toBeNull();
      expect(mockGenerateTrainingPlan).not.toHaveBeenCalled();
    });

    it('keeps the generate CTA when the coach enabled engine plans', async () => {
      mockUser = { name: 'Ada', coach: { ...coach, engine_plans: true } };

      render(<Hoy />);

      expect(await screen.findByText('Generar mi plan')).toBeOnTheScreen();
    });

    it('shows the coach plans when they exist', async () => {
      mockUser = { name: 'Ada', coach: { ...coach, engine_plans: false } };
      mockLatestTrainingPlan.mockResolvedValue(trainingPlan);
      mockLatestNutritionPlan.mockResolvedValue(nutritionPlan);

      render(<Hoy />);

      expect(await screen.findByText('Empezar entreno')).toBeOnTheScreen();
      expect(screen.queryByText('Tu entrenador prepara tu plan')).toBeNull();
    });

    it('turns a 409 from generate into the waiting state instead of an error', async () => {
      mockGenerateTrainingPlan.mockRejectedValue(new ApiError(409, 'Tu entrenador prepara tus planes'));
      mockGenerateNutritionPlan.mockRejectedValue(new ApiError(409, 'Tu entrenador prepara tus planes'));

      render(<Hoy />);
      fireEvent.press(await screen.findByText('Generar mi plan'));

      expect(await screen.findByText('Tu entrenador prepara tu plan')).toBeOnTheScreen();
      expect(screen.getByText('En cuanto lo tenga listo, lo verás aquí.')).toBeOnTheScreen();
      expect(screen.queryByText('No pudimos generar el plan. Inténtalo de nuevo.')).toBeNull();
    });
  });

  it('lists every session of today with the coach tag and the skipped state (NUTRI-054)', async () => {
    mockLatestTrainingPlan.mockResolvedValue({
      ...trainingPlan,
      days: trainingPlan.days.map((day) => (day.day === 3 ? { ...day, session_ids: ['s2', 's3'] } : day)),
      sessions: [
        ...trainingPlan.sessions,
        { ...trainingPlan.sessions[1], id: 's3', name: 'Movilidad', origin: 'coach', skipped: true },
      ],
    });

    render(<Hoy />);

    expect(await screen.findByLabelText('Entreno de hoy, Carrera, pendiente')).toBeOnTheScreen();
    expect(screen.getByLabelText('Entreno de hoy, Movilidad, no hecho')).toBeOnTheScreen();
    expect(screen.getByText('De tu entrenador')).toBeOnTheScreen();
    expect(screen.getByText('No la has hecho')).toBeOnTheScreen();

    fireEvent.press(screen.getByRole('button', { name: 'Ver entreno: Movilidad' }));
    expect(mockPush).toHaveBeenCalledWith({ pathname: '/(app)/training/[id]', params: { id: 't1', sessionId: 's3' } });
  });

  it('shows the served kcal of a meal when the backend sends them (NUTRI-054)', async () => {
    mockLatestNutritionPlan.mockResolvedValue({
      ...nutritionPlan,
      meals: nutritionPlan.meals.map((meal) => (meal.id === 'm1' ? { ...meal, kcal: 1275 } : meal)),
    });

    render(<Hoy />);

    expect(await screen.findByText('1 275 kcal')).toBeOnTheScreen();
  });

  describe('PDF of the week (NUTRI-039)', () => {
    const button = () => screen.queryByRole('button', { name: 'Compartir PDF de la semana' });

    it('is offered with a plan, even one still to come', async () => {
      mockLatestTrainingPlan.mockResolvedValue({ ...trainingPlan, ...outsideWeek('upcoming', '2026-10-26') });
      mockLatestNutritionPlan.mockResolvedValue(null);

      render(<Hoy />);

      expect(await screen.findByText(/Tu plan empieza/)).toBeOnTheScreen();
      expect(button()).toBeOnTheScreen();
    });

    it('is hidden without a plan', async () => {
      mockLatestTrainingPlan.mockResolvedValue(null);
      mockLatestNutritionPlan.mockResolvedValue(null);

      render(<Hoy />);

      expect(await screen.findByText('Aún no tienes plan')).toBeOnTheScreen();
      expect(button()).toBeNull();
    });

    it('is hidden once the week has finished', async () => {
      mockLatestTrainingPlan.mockResolvedValue({ ...trainingPlan, ...outsideWeek('finished') });
      mockLatestNutritionPlan.mockResolvedValue(null);

      render(<Hoy />);

      expect(await screen.findByText(/Tu semana ha terminado/)).toBeOnTheScreen();
      expect(button()).toBeNull();
    });
  });

  describe('loading, error and partial states (NUTRI-112)', () => {
    const serverError = () => new ApiError(500, 'boom');

    it('keeps the header and shows a skeleton while loading, never a lone spinner (B2)', async () => {
      mockLatestTrainingPlan.mockReturnValue(new Promise(() => {}));

      render(<Hoy />);

      expect(screen.getByText('Hola, Ada')).toBeOnTheScreen();
      expect(screen.getByTestId('hoy-skeleton')).toBeOnTheScreen();
      expect(screen.getByLabelText('Cargando…')).toBeOnTheScreen();
      expect(screen.queryByText('Generar mi plan')).toBeNull();
    });

    it('shows an error with Reintentar instead of «Aún no tienes plan» when the plans fail (B1)', async () => {
      mockLatestTrainingPlan.mockRejectedValue(serverError());
      mockLatestNutritionPlan.mockRejectedValue(serverError());

      render(<Hoy />);

      expect(await screen.findByText('No hemos podido cargar esto')).toBeOnTheScreen();
      expect(screen.queryByText('Aún no tienes plan')).toBeNull();
      expect(screen.queryByText('Generar mi plan')).toBeNull();
      expect(mockGenerateTrainingPlan).not.toHaveBeenCalled();

      mockLatestTrainingPlan.mockResolvedValue(trainingPlan);
      mockLatestNutritionPlan.mockResolvedValue(nutritionPlan);
      fireEvent.press(screen.getByRole('button', { name: 'Reintentar' }));

      expect(await screen.findByText('Empezar entreno')).toBeOnTheScreen();
      expect(mockLatestTrainingPlan).toHaveBeenCalledTimes(2);
    });

    it('says to check the connection when offline (B1)', async () => {
      mockLatestTrainingPlan.mockRejectedValue(new ApiError(0, 'offline', 'offline'));
      mockLatestNutritionPlan.mockRejectedValue(new ApiError(0, 'offline', 'offline'));

      render(<Hoy />);

      expect(await screen.findByText('Sin conexión')).toBeOnTheScreen();
      expect(screen.getByRole('button', { name: 'Reintentar' })).toBeOnTheScreen();
      expect(screen.queryByText('Generar mi plan')).toBeNull();
    });

    it('is an error, not the empty state, when one plan fails and the other does not exist (B1)', async () => {
      mockLatestTrainingPlan.mockRejectedValue(serverError());
      mockLatestNutritionPlan.mockResolvedValue(null);

      render(<Hoy />);

      expect(await screen.findByText('No hemos podido cargar esto')).toBeOnTheScreen();
      expect(screen.queryByText('Generar mi plan')).toBeNull();
    });

    it('treats a 404 as «no plan yet», not as a failure', async () => {
      mockLatestTrainingPlan.mockRejectedValue(new ApiError(404, 'not found'));
      mockLatestNutritionPlan.mockResolvedValue(null);

      render(<Hoy />);

      expect(await screen.findByText('Aún no tienes plan')).toBeOnTheScreen();
      expect(screen.getByText('Generar mi plan')).toBeOnTheScreen();
    });

    it('keeps the meals and says the workout did not load when only training fails (B3)', async () => {
      mockLatestTrainingPlan.mockRejectedValue(serverError());

      render(<Hoy />);

      expect(await screen.findByText('Falta parte de tu día')).toBeOnTheScreen();
      expect(screen.getByText('No se ha cargado tu entreno. Pulsa Reintentar o vuelve en un rato.')).toBeOnTheScreen();
      expect(screen.getAllByText('Ensalada de pollo').length).toBeGreaterThan(0);
      expect(screen.queryByText('Generar mi plan')).toBeNull();

      mockLatestTrainingPlan.mockResolvedValue(trainingPlan);
      fireEvent.press(screen.getByRole('button', { name: 'Reintentar' }));

      expect(await screen.findByText('Empezar entreno')).toBeOnTheScreen();
      expect(screen.queryByText('Falta parte de tu día')).toBeNull();
    });

    it('says when the streak and the notices count did not load instead of hiding them (B3)', async () => {
      mockGetProgress.mockRejectedValue(serverError());
      mockListNotices.mockRejectedValue(serverError());

      render(<Hoy />);

      expect(
        await screen.findByText('No se ha cargado tus avisos y tu racha. Pulsa Reintentar o vuelve en un rato.'),
      ).toBeOnTheScreen();
      expect(screen.getByText('Empezar entreno')).toBeOnTheScreen();
    });

    it('does not nag for the check-in when the check-ins did not load', async () => {
      mockListCheckins.mockRejectedValue(serverError());

      render(<Hoy />);

      await screen.findByText('Empezar entreno');
      expect(screen.queryByText('Hacer check-in')).toBeNull();
    });

    it('shows the duration of a run with a single exercise, not «1 ejercicio» (B52)', async () => {
      const run = {
        ...trainingPlan.sessions[1],
        type: 'long_run',
        duration_minutes: 105,
        exercises: [
          {
            session_exercise_id: 'se1',
            exercise: { id: 'e1', name: 'Tirada', muscle_group: null, equipment: null, type: null, image_url: null },
            sets: null,
            reps: null,
            rpe: null,
            rest_seconds: null,
          },
        ],
      };
      mockLatestTrainingPlan.mockResolvedValue({ ...trainingPlan, sessions: [trainingPlan.sessions[0], run] });

      render(<Hoy />);

      expect(await screen.findByText('105 min')).toBeOnTheScreen();
      expect(screen.getAllByText('Tirada larga').length).toBeGreaterThan(0);
      expect(screen.queryByText(/1 ejercicio/)).toBeNull();
    });

    it('labels the messages and notices buttons with visible text (B9)', async () => {
      mockUser = { name: 'Ada', coach: { id: 'cc1', coach_name: 'Marta', organization_name: 'M', since: null } };

      render(<Hoy />);

      await screen.findByText('Empezar entreno');
      expect(screen.getByText('Mensajes')).toBeOnTheScreen();
      expect(screen.getByText('Avisos')).toBeOnTheScreen();
    });
  });
});
