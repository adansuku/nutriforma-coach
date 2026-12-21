import React from 'react';
import { act, fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import RecipeDetail from '@/app/(app)/recipe/[id]';
import { ApiError } from '@/api/client';
import * as recipesApi from '@/api/recipes';
import * as substitutionsApi from '@/api/substitutions';
import { takeChange } from '@/features/plan/change-notice';
import { Chip } from '@/components/ui/chip';
import { Tag } from '@/components/ui/tag';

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
    // Servings and diet labels inform: static Tags, never a selected Chip
    // (B45); the meal-slot tag is left out (B41).
    expect(screen.UNSAFE_getAllByType(Tag).map((tag) => tag.props.label)).toEqual(['1 ración', 'Fermentado']);
    expect(screen.UNSAFE_queryAllByType(Chip)).toHaveLength(0);
    expect(screen.queryByText('Desayuno')).toBeNull();
    // Same rows as the macros of Comidas (B46).
    expect(screen.getByRole('header', { name: 'Por ración' })).toBeOnTheScreen();
    expect(screen.getByLabelText('Energía: 450 kcal')).toBeOnTheScreen();
    expect(screen.getByLabelText('Proteína: 20 g')).toBeOnTheScreen();
    expect(screen.getByLabelText('Hidratos: 70 g')).toBeOnTheScreen();
    expect(screen.getByLabelText('Grasas: 10 g')).toBeOnTheScreen();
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

  it('says the recipe is no longer available on a 404', async () => {
    mockGetRecipe.mockRejectedValue(new ApiError(404, 'x'));
    render(<RecipeDetail />);

    expect(await screen.findByText('Esta receta ya no está disponible')).toBeOnTheScreen();
    expect(screen.queryByRole('button', { name: 'Reintentar' })).toBeNull();
  });

  it('keeps the header and shows a skeleton while the recipe loads', async () => {
    mockGetRecipe.mockReturnValue(new Promise(() => {}));
    render(<RecipeDetail />);

    expect(screen.getByText('Receta')).toBeOnTheScreen();
    expect(screen.getByLabelText('Cargando…')).toBeOnTheScreen();
    await act(async () => {});
  });

  it('shows an error with Reintentar on a server failure, not «not found» (B47)', async () => {
    mockGetRecipe.mockRejectedValueOnce(new ApiError(500, 'boom'));
    render(<RecipeDetail />);

    expect(await screen.findByText('No hemos podido cargar esto')).toBeOnTheScreen();
    expect(screen.queryByText('Esta receta ya no está disponible')).toBeNull();
    expect(screen.queryByText('Cambiar')).toBeNull();

    fireEvent.press(screen.getByRole('button', { name: 'Reintentar' }));

    expect(await screen.findByText('Gachas de avena')).toBeOnTheScreen();
  });

  it('says to check the connection when offline', async () => {
    mockGetRecipe.mockRejectedValue(new ApiError(0, 'x', 'offline'));
    render(<RecipeDetail />);

    expect(await screen.findByText('Sin conexión')).toBeOnTheScreen();
  });

  it('offers alternatives that fit the meal slot it was opened from (B43)', async () => {
    mockParams = { ...mockParams, mealType: 'breakfast' };
    mockListRecipes.mockResolvedValue([
      { id: 'r3', name: 'Tortilla', kcal: 500, tags: ['dinner'], image_url: null },
      { id: 'r4', name: 'Tostada', kcal: 300, tags: ['breakfast', 'snack'], image_url: null },
    ]);
    render(<RecipeDetail />);

    fireEvent.press(await screen.findByText('Cambiar'));

    expect(await screen.findByText('Tostada')).toBeOnTheScreen();
    expect(screen.queryByText('Tortilla')).toBeNull();
  });

  it('says the alternatives did not load and retries', async () => {
    mockListRecipes.mockRejectedValueOnce(new ApiError(0, 'Sin red', 'offline'));
    render(<RecipeDetail />);

    fireEvent.press(await screen.findByText('Cambiar'));

    expect(await screen.findByLabelText('No pudimos cargar las alternativas. Sin red')).toBeOnTheScreen();
    expect(screen.queryByText('No hay alternativas disponibles.')).toBeNull();

    fireEvent.press(screen.getByRole('button', { name: 'Reintentar' }));

    expect(await screen.findByText('Tortilla')).toBeOnTheScreen();
  });

  it('changes the meal recipe and goes back', async () => {
    render(<RecipeDetail />);

    fireEvent.press(await screen.findByText('Cambiar'));
    fireEvent.press(await screen.findByText('Tortilla'));
    fireEvent.press(screen.getByText('Confirmar cambio'));

    await waitFor(() => expect(mockSubstitute).toHaveBeenCalledWith('m1', { recipe_id: 'r3', reason: undefined }));
    await waitFor(() => expect(mockBack).toHaveBeenCalled());
    // The meals it returns to say so (B37).
    expect(takeChange('meal')).toBe(true);
  });

  it('shows the reason when the change is rejected', async () => {
    mockSubstitute.mockRejectedValue(new ApiError(422, 'Comida fijada por tu entrenador'));
    render(<RecipeDetail />);

    fireEvent.press(await screen.findByText('Cambiar'));
    fireEvent.press(await screen.findByText('Tortilla'));
    fireEvent.press(screen.getByText('Confirmar cambio'));

    expect(await screen.findByText('Comida fijada por tu entrenador')).toBeOnTheScreen();
    expect(mockBack).not.toHaveBeenCalled();
    expect(takeChange('meal')).toBe(false);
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
