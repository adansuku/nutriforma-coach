import React from 'react';
import { fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import NutritionDetail from '@/app/(app)/nutrition/[id]';
import * as completionsApi from '@/api/completions';
import * as plansApi from '@/api/plans';
import * as recipesApi from '@/api/recipes';
import * as substitutionsApi from '@/api/substitutions';

jest.mock('expo-router', () => ({
  useLocalSearchParams: () => ({ id: 'n1' }),
  useRouter: () => ({ back: jest.fn() }),
}));
jest.mock('@/api/plans');
jest.mock('@/api/recipes');
jest.mock('@/api/substitutions');
jest.mock('@/api/completions');

const mockGetNutritionPlan = plansApi.getNutritionPlan as jest.Mock;
const mockListRecipes = recipesApi.listRecipes as jest.Mock;
const mockSubstitute = substitutionsApi.substituteMeal as jest.Mock;
const mockCompleteMeal = completionsApi.completeMeal as jest.Mock;
const mockUncompleteMeal = completionsApi.uncompleteMeal as jest.Mock;

const today = new Date();
const sixDaysAgo = new Date(today);
sixDaysAgo.setDate(today.getDate() - 6);
const iso = (date: Date) =>
  `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}-${String(date.getDate()).padStart(2, '0')}`;

const plan = {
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
      recipe: {
        id: 'r1',
        name: 'Ensalada de pollo',
        kcal: 850,
        protein: 45,
        carbs: 80,
        fat: 25,
        tags: ['fermented'],
        image_url: null,
      },
    },
    {
      id: 'm2',
      day: 7,
      type: 'dinner',
      recipe: {
        id: 'r2',
        name: 'Salmón con verduras',
        kcal: 900,
        protein: 50,
        carbs: 70,
        fat: 30,
        tags: [],
        image_url: 'https://x.test/s.jpg',
      },
    },
  ],
};

describe('Nutrition detail', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockGetNutritionPlan.mockResolvedValue(plan);
    mockListRecipes.mockResolvedValue([
      { id: 'r1', name: 'Ensalada de pollo', kcal: 850, image_url: null },
      { id: 'r3', name: 'Tortilla de espinacas', kcal: 500, image_url: null },
    ]);
    mockSubstitute.mockResolvedValue({ substitution_id: 'sub1' });
  });

  it('shows the macros and the meals of the day', async () => {
    render(<NutritionDetail />);

    expect(await screen.findByText('Comida del día')).toBeOnTheScreen();
    expect(screen.getByText('1 750 / 2 340')).toBeOnTheScreen();
    expect(screen.getByText(/Proteína · 95 \/ 150/)).toBeOnTheScreen();
    expect(screen.getByText('Ensalada de pollo')).toBeOnTheScreen();
    expect(screen.getByText('Fermentado')).toBeOnTheScreen();
  });

  it('changes a meal and reloads the plan', async () => {
    render(<NutritionDetail />);

    fireEvent.press((await screen.findAllByText('Cambiar'))[0]);
    fireEvent.press(await screen.findByText('Tortilla de espinacas'));
    fireEvent.press(screen.getByText('No me gusta'));
    fireEvent.press(screen.getByText('Confirmar cambio'));

    await waitFor(() => expect(mockSubstitute).toHaveBeenCalledWith('m1', { recipe_id: 'r3', reason: 'disliked' }));
    expect(mockGetNutritionPlan).toHaveBeenCalledTimes(2);
  });

  describe('marking meals as done (NUTRI-024)', () => {
    const target = { kcal: 2_340, protein: 150, carbs: 240, fat: 70 };
    const zero = { kcal: 0, protein: 0, carbs: 0, fat: 0 };
    const withIntake = {
      ...plan,
      intake_by_day: [
        { day: 1, consumed: { kcal: 400, protein: 20, carbs: 50, fat: 10 }, target },
        { day: 7, consumed: zero, target },
      ],
    };
    const kcalOf = (value: string) => `${value} de 2 340 kcal consumidas`;

    it('paints the consumed kcal of today from intake_by_day', async () => {
      mockGetNutritionPlan.mockResolvedValue(withIntake);
      render(<NutritionDetail />);

      expect(await screen.findByLabelText(kcalOf('0'))).toBeOnTheScreen();
      expect(screen.getByText('0 / 2 340')).toBeOnTheScreen();
      expect(screen.getByText('Consumidas · kcal')).toBeOnTheScreen();
      expect(screen.getByText(/Proteína · 0 \/ 150/)).toBeOnTheScreen();
    });

    it('toggles a meal and updates the header with the API intake', async () => {
      mockGetNutritionPlan.mockResolvedValue(withIntake);
      mockCompleteMeal.mockResolvedValue({
        meal_id: 'm1',
        completed: true,
        completed_at: '2026-12-16T10:00:00Z',
        intake: { day: 7, consumed: { kcal: 850, protein: 45, carbs: 80, fat: 25 }, target },
      });
      render(<NutritionDetail />);

      const check = await screen.findByRole('checkbox', { name: 'Comida: Ensalada de pollo' });
      fireEvent.press(check);

      expect(screen.getByRole('checkbox', { name: 'Comida: Ensalada de pollo' })).toBeChecked();
      await waitFor(() => expect(mockCompleteMeal).toHaveBeenCalledWith('m1'));
      expect(await screen.findByText('850 / 2 340')).toBeOnTheScreen();
      expect(screen.getByLabelText(kcalOf('850'))).toBeOnTheScreen();
      expect(screen.getByText(/Proteína · 45 \/ 150/)).toBeOnTheScreen();
    });

    it('unmarks a meal that was saved as done', async () => {
      mockGetNutritionPlan.mockResolvedValue({
        ...withIntake,
        meals: [{ ...plan.meals[0], completed: true, completed_at: '2026-12-16T10:00:00Z' }, plan.meals[1]],
        intake_by_day: [{ day: 7, consumed: { kcal: 850, protein: 45, carbs: 80, fat: 25 }, target }],
      });
      mockUncompleteMeal.mockResolvedValue({
        meal_id: 'm1',
        completed: false,
        completed_at: null,
        intake: { day: 7, consumed: zero, target },
      });
      render(<NutritionDetail />);

      const check = await screen.findByRole('checkbox', { name: 'Comida: Ensalada de pollo' });
      expect(check).toBeChecked();
      expect(screen.getByText('850 / 2 340')).toBeOnTheScreen();

      fireEvent.press(check);

      await waitFor(() => expect(mockUncompleteMeal).toHaveBeenCalledWith('m1'));
      expect(await screen.findByText('0 / 2 340')).toBeOnTheScreen();
      expect(screen.getByRole('checkbox', { name: 'Comida: Ensalada de pollo' })).not.toBeChecked();
    });

    it('rolls back the check and keeps the header when the API fails', async () => {
      mockGetNutritionPlan.mockResolvedValue(withIntake);
      mockCompleteMeal.mockRejectedValue(new Error('offline'));
      render(<NutritionDetail />);

      fireEvent.press(await screen.findByRole('checkbox', { name: 'Cena: Salmón con verduras' }));

      expect(
        await screen.findByText('No pudimos guardar el cambio. Revisa tu conexión e inténtalo de nuevo.'),
      ).toBeOnTheScreen();
      expect(screen.getByRole('checkbox', { name: 'Cena: Salmón con verduras' })).not.toBeChecked();
      expect(screen.getByText('0 / 2 340')).toBeOnTheScreen();
    });
  });
});
