import React from 'react';
import { fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import NutritionDetail from '@/app/(app)/nutrition/[id]';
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

const mockGetNutritionPlan = plansApi.getNutritionPlan as jest.Mock;
const mockListRecipes = recipesApi.listRecipes as jest.Mock;
const mockSubstitute = substitutionsApi.substituteMeal as jest.Mock;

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
});
