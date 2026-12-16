import React from 'react';
import { fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import Hoy from '@/app/(app)/plan';
import * as checkinsApi from '@/api/checkins';
import * as plansApi from '@/api/plans';
import { ApiError } from '@/api/client';

const mockPush = jest.fn();

jest.mock('expo-router', () => ({
  useRouter: () => ({ push: mockPush }),
  useFocusEffect: (callback: () => void) => jest.requireActual('react').useEffect(callback, [callback]),
}));
let mockUser: Record<string, unknown> = { name: 'Ada' };
jest.mock('@/auth/context', () => ({ useAuth: () => ({ user: mockUser }) }));
jest.mock('@/api/plans');
jest.mock('@/api/checkins');

const mockLatestTrainingPlan = plansApi.latestTrainingPlan as jest.Mock;
const mockLatestNutritionPlan = plansApi.latestNutritionPlan as jest.Mock;
const mockGenerateTrainingPlan = plansApi.generateTrainingPlan as jest.Mock;
const mockGenerateNutritionPlan = plansApi.generateNutritionPlan as jest.Mock;
const mockListCheckins = checkinsApi.listCheckins as jest.Mock;

// Relative dates keep the test valid on any run day: six days after the start
// is plan day 7.
const today = new Date();
const sixDaysAgo = new Date(today);
sixDaysAgo.setDate(today.getDate() - 6);

const iso = (date: Date) =>
  `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}-${String(date.getDate()).padStart(2, '0')}`;

const trainingPlan = {
  id: 't1',
  starts_on: iso(sixDaysAgo),
  week: 1,
  status: 'active',
  sessions: [
    { id: 's1', day: 1, type: 'strength', duration_minutes: 45, exercises: [] },
    {
      id: 's2',
      day: 7,
      type: 'run',
      duration_minutes: 45,
      exercises: [],
    },
  ],
};

const nutritionPlan = {
  id: 'n1',
  starts_on: iso(sixDaysAgo),
  week: 1,
  target_kcal: 2_340,
  protein: 150,
  carbs: 240,
  fat: 70,
  meals: [
    {
      id: 'm1',
      day: 7,
      type: 'lunch',
      recipe: { id: 'r1', name: 'Ensalada de pollo', kcal: 850, tags: [], image_url: null },
    },
    {
      id: 'm2',
      day: 7,
      type: 'dinner',
      recipe: { id: 'r2', name: 'Salmón con verduras', kcal: 650, tags: [], image_url: 'https://x.test/s.jpg' },
    },
    {
      id: 'm0',
      day: 1,
      type: 'breakfast',
      recipe: { id: 'r0', name: 'Desayuno del día 1', kcal: 400, tags: [], image_url: null },
    },
  ],
};

const restDayPlan = {
  ...trainingPlan,
  sessions: [{ id: 's1', day: 1, type: 'strength', duration_minutes: 45, exercises: [] }],
};

describe('Hoy screen', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockUser = { name: 'Ada' };
    mockLatestTrainingPlan.mockResolvedValue(trainingPlan);
    mockLatestNutritionPlan.mockResolvedValue(nutritionPlan);
    mockListCheckins.mockResolvedValue([]);
  });

  it('shows the workout and the meals of the real day', async () => {
    render(<Hoy />);

    expect(await screen.findByText('Hola, Ada')).toBeOnTheScreen();
    expect(screen.getAllByText('Entreno de hoy').length).toBeGreaterThan(0);
    expect(screen.getByText('Carrera')).toBeOnTheScreen();
    expect(screen.getByText('45 min')).toBeOnTheScreen();

    expect(screen.getByText('Ensalada de pollo')).toBeOnTheScreen();
    expect(screen.getByText('Salmón con verduras')).toBeOnTheScreen();
    expect(screen.queryByText('Desayuno del día 1')).toBeNull();

    expect(screen.getByText('1 500 / 2 340')).toBeOnTheScreen();
    expect(screen.getByText('Comida · Ensalada de pollo')).toBeOnTheScreen();
    expect(screen.getByText('Cena · Salmón con verduras')).toBeOnTheScreen();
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

  it('shows the rest day without a workout button', async () => {
    mockLatestTrainingPlan.mockResolvedValue(restDayPlan);

    render(<Hoy />);

    expect(await screen.findByText('Hoy toca descanso')).toBeOnTheScreen();
    expect(screen.queryByText('Empezar entreno')).toBeNull();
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

  it('shows the check-in card when the last one is a week old', async () => {
    mockListCheckins.mockResolvedValue([{ id: 'c1', date: iso(new Date(today.getTime() - 7 * 86_400_000)) }]);

    render(<Hoy />);

    expect(await screen.findByText('Tu check-in de la semana')).toBeOnTheScreen();
    expect(screen.getByText('Hacer check-in')).toBeOnTheScreen();
  });

  it('hides the check-in card when it was done today', async () => {
    mockListCheckins.mockResolvedValue([{ id: 'c1', date: iso(today) }]);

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
          day: 7,
          consumed: { kcal: 850, protein: 45, carbs: 80, fat: 25 },
          target: { kcal: 2_340, protein: 150, carbs: 240, fat: 70 },
        },
      ],
    });

    render(<Hoy />);

    expect(await screen.findByText('Entreno completado')).toBeOnTheScreen();
    expect(screen.getByText('Ver entreno')).toBeOnTheScreen();
    expect(screen.queryByText('Empezar entreno')).toBeNull();

    expect(screen.getByText('850 / 2 340')).toBeOnTheScreen();
    expect(screen.getByLabelText('850 de 2 340 kcal consumidas')).toBeOnTheScreen();
    expect(screen.getByText('Consumidas · kcal')).toBeOnTheScreen();

    expect(screen.getByLabelText('Entreno de hoy, hecho')).toBeOnTheScreen();
    expect(screen.getByLabelText('Comida · Ensalada de pollo, hecho')).toBeOnTheScreen();
    expect(screen.getByLabelText('Cena · Salmón con verduras, pendiente')).toBeOnTheScreen();
  });

  it('keeps the planned kcal when the payload has no intake yet', async () => {
    render(<Hoy />);

    expect(await screen.findByText('1 500 / 2 340')).toBeOnTheScreen();
    expect(screen.getByText('Planificado · kcal')).toBeOnTheScreen();
    expect(screen.getByLabelText('Entreno de hoy, pendiente')).toBeOnTheScreen();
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
});
