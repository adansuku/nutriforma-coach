import React from 'react';
import { fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import RecipeDetail from '@/app/(app)/recipe/[id]';
import { ApiError } from '@/api/client';
import * as recipesApi from '@/api/recipes';
import * as substitutionsApi from '@/api/substitutions';

let mockParams: Record<string, string> = {};
const mockBack = jest.fn();
jest.mock('expo-router', () => ({
  useLocalSearchParams: () => mockParams,
  useFocusEffect: (callback: () => void) => {
    jest.requireActual('react').useEffect(callback, [callback]);
  },
  useRouter: () => ({ back: mockBack, replace: jest.fn(), canGoBack: () => true }),
}));
jest.mock('@/api/recipes');
jest.mock('@/api/substitutions');

const mockGetRecipe = recipesApi.getRecipe as jest.Mock;
const mockListRecipes = recipesApi.listRecipes as jest.Mock;
const mockSubstitute = substitutionsApi.substituteMeal as jest.Mock;

const recipe = {
  id: 'r1',
  name: 'Gachas de avena',
  kcal: 450,
  protein: 20,
  carbs: 70,
  fat: 10,
  tags: ['fermented', 'breakfast'],
  image_url: null,
  base_servings: 2,
  fiber_g: 5,
  foods: [
    { food: { id: 'f1', name: 'Avena', household_unit: null }, quantity_g: 100, note: null },
    { food: { id: 'f2', name: 'Leche', household_unit: null }, quantity_g: 250, note: 'templada' },
  ],
  instructions: 'Calienta la leche\n\n  Añade la avena  \nRemueve 5 minutos',
};

describe('Recipe detail', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockParams = { id: 'r1', mealId: 'm1', servings: '1', allowChange: 'true' };
    mockGetRecipe.mockResolvedValue(recipe);
    mockListRecipes.mockResolvedValue([
      { id: 'r1', name: 'Gachas de avena', kcal: 450, image_url: null },
      { id: 'r3', name: 'Tortilla', kcal: 500, image_url: null },
    ]);
    mockSubstitute.mockResolvedValue({ substitution_id: 's1' });
  });

  it('shows macros, servings, tags and the numbered steps', async () => {
    render(<RecipeDetail />);

    expect(await screen.findByText('Gachas de avena')).toBeOnTheScreen();
    expect(mockGetRecipe).toHaveBeenCalledWith('r1');
    expect(screen.getByText('1 ración')).toBeOnTheScreen();
    expect(screen.getByText('Fermentado')).toBeOnTheScreen();
    expect(screen.getByText('Desayuno')).toBeOnTheScreen();
    expect(screen.getByText(/450 kcal · Proteína 20 g · Hidratos 70 g · Grasas 10 g/)).toBeOnTheScreen();
    expect(screen.getByText('Calienta la leche')).toBeOnTheScreen();
    expect(screen.getByText('Añade la avena')).toBeOnTheScreen();
    expect(screen.getByText('Remueve 5 minutos')).toBeOnTheScreen();
    expect(screen.getAllByText(/^[123]$/)).toHaveLength(3);
  });

  it('scales the ingredients by servings over base servings', async () => {
    mockParams = { ...mockParams, servings: '1.5' };
    render(<RecipeDetail />);

    // 100 g × 1.5 / 2 = 75; 250 g × 1.5 / 2 = 187.5 → 188.
    expect(await screen.findByText('75 g')).toBeOnTheScreen();
    expect(screen.getByText('188 g')).toBeOnTheScreen();
    expect(screen.getByText('Leche (templada)')).toBeOnTheScreen();
  });

  it('shows an empty state when the recipe has no steps', async () => {
    mockGetRecipe.mockResolvedValue({ ...recipe, instructions: null });
    render(<RecipeDetail />);

    expect(await screen.findByText('Sin instrucciones todavía.')).toBeOnTheScreen();
  });

  it('shows not found when the recipe cannot be loaded', async () => {
    mockGetRecipe.mockRejectedValue(new ApiError(404, 'x'));
    render(<RecipeDetail />);

    expect(await screen.findByText('No encontramos esta receta.')).toBeOnTheScreen();
  });

  it('changes the meal recipe and goes back', async () => {
    render(<RecipeDetail />);

    fireEvent.press(await screen.findByText('Cambiar'));
    fireEvent.press(await screen.findByText('Tortilla'));
    fireEvent.press(screen.getByText('Confirmar cambio'));

    await waitFor(() => expect(mockSubstitute).toHaveBeenCalledWith('m1', { recipe_id: 'r3', reason: undefined }));
    await waitFor(() => expect(mockBack).toHaveBeenCalled());
  });

  it('shows the reason when the change is rejected', async () => {
    mockSubstitute.mockRejectedValue(new ApiError(422, 'Comida fijada por tu entrenador'));
    render(<RecipeDetail />);

    fireEvent.press(await screen.findByText('Cambiar'));
    fireEvent.press(await screen.findByText('Tortilla'));
    fireEvent.press(screen.getByText('Confirmar cambio'));

    expect(await screen.findByText('Comida fijada por tu entrenador')).toBeOnTheScreen();
    expect(mockBack).not.toHaveBeenCalled();
  });

  it('hides Cambiar when the meal does not allow substitutions or is unknown', async () => {
    mockParams = { id: 'r1', mealId: 'm1', servings: '1', allowChange: 'false' };
    const { unmount } = render(<RecipeDetail />);
    await screen.findByText('Gachas de avena');
    expect(screen.queryByText('Cambiar')).toBeNull();
    unmount();

    mockParams = { id: 'r1' };
    render(<RecipeDetail />);
    await screen.findByText('Gachas de avena');
    expect(screen.queryByText('Cambiar')).toBeNull();
  });

  it('does not number twice the steps that already carry a number', async () => {
    mockGetRecipe.mockResolvedValue({ ...recipe, instructions: '1. Prepara todo.\n2) Cocina.\n- Sirve 2.5 cazos.' });
    render(<RecipeDetail />);

    expect(await screen.findByText('Prepara todo.')).toBeOnTheScreen();
    expect(screen.getByText('Cocina.')).toBeOnTheScreen();
    expect(screen.getByText('Sirve 2.5 cazos.')).toBeOnTheScreen();
  });

  it('does not show the previous recipe while another one loads', async () => {
    const view = render(<RecipeDetail />);
    await screen.findByText('Gachas de avena');

    mockParams = { ...mockParams, id: 'r3', mealId: 'm2' };
    mockGetRecipe.mockReturnValue(new Promise(() => {}));
    view.rerender(<RecipeDetail />);

    expect(mockGetRecipe).toHaveBeenLastCalledWith('r3');
    expect(screen.queryByText('Gachas de avena')).toBeNull();
  });
});
