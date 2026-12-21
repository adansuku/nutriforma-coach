import React from 'react';
import { act, fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import NutritionDetail from '@/app/(app)/nutrition/[id]';
import { ApiError } from '@/api/client';
import * as completionsApi from '@/api/completions';
import * as plansApi from '@/api/plans';
import * as recipesApi from '@/api/recipes';
import * as substitutionsApi from '@/api/substitutions';
import { ProgressRing } from '@/components/ui/progress-ring';
import { Tag } from '@/components/ui/tag';
import { announceChange } from '@/features/plan/change-notice';

// The route stays mounted in the `(app)` Tabs: focus runs the effects on
// mount, and `mockFocusAgain` replays every live focus callback the way
// expo-router does when the user comes back to the already-mounted screen.
const mockFocusCallbacks = new Set<() => void>();
const mockFocusAgain = () => act(async () => { mockFocusCallbacks.forEach((callback) => callback()); });
const mockReplace = jest.fn();
const mockPush = jest.fn();
const mockSetParams = jest.fn();
let mockParams: Record<string, string> = { id: 'n1' };
jest.mock('expo-router', () => ({
  useLocalSearchParams: () => mockParams,
  useRouter: () => ({ back: jest.fn(), replace: mockReplace, push: mockPush, setParams: mockSetParams, canGoBack: () => false }),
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
jest.mock('@/api/plans');
jest.mock('@/api/recipes');
jest.mock('@/api/substitutions');
jest.mock('@/api/completions');

const mockGetNutritionPlan = plansApi.getNutritionPlan as jest.Mock;
const mockListRecipes = recipesApi.listRecipes as jest.Mock;
const mockSubstitute = substitutionsApi.substituteMeal as jest.Mock;
const mockCompleteMeal = completionsApi.completeMeal as jest.Mock;
const mockUncompleteMeal = completionsApi.uncompleteMeal as jest.Mock;

// Fixed calendar (NUTRI-023): plan from Monday 2026-10-19; the backend says
// today is day 3 (Wednesday 21). Day 5 (Friday) has its own meal.
const dateOfDay = (day: number) => `2026-10-${String(18 + day).padStart(2, '0')}`;

const plan = {
  id: 'n1',
  starts_on: '2026-10-19',
  ends_on: '2026-10-25',
  today_day: 3,
  period: 'current',
  days: Array.from({ length: 7 }, (_, index) => ({ day: index + 1, date: dateOfDay(index + 1) })),
  week: 1,
  target_kcal: 2_340,
  protein: 150,
  carbs: 240,
  fat: 70,
  meals: [
    {
      id: 'm1',
      day: 3,
      date: dateOfDay(3),
      time: '14:00',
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
      day: 3,
      date: dateOfDay(3),
      time: '21:00',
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
    {
      id: 'm5',
      day: 5,
      date: dateOfDay(5),
      time: '08:00',
      type: 'breakfast',
      recipe: {
        id: 'r5',
        name: 'Gachas de avena',
        kcal: 450,
        protein: 20,
        carbs: 70,
        fat: 10,
        tags: [],
        image_url: null,
      },
    },
  ],
};

// The ring shows the consumed kcal and the target on two lines.
function ringText() {
  const { label, sublabel } = screen.UNSAFE_getByType(ProgressRing).props;
  return `${label} ${sublabel}`;
}

describe('Nutrition detail', () => {
  it('opens the recipe detail with the meal, servings and change permission', async () => {
    mockGetNutritionPlan.mockResolvedValue(plan);
    render(<NutritionDetail />);

    fireEvent.press(await screen.findByRole('link', { name: 'Ver receta: Ensalada de pollo' }));

    expect(mockPush).toHaveBeenCalledWith({
      pathname: '/(app)/recipe/[id]',
      params: { id: 'r1', mealId: 'm1', mealType: 'lunch', servings: '1', allowChange: 'true' },
    });
    // Keeps the day in view for the way back.
    expect(mockSetParams).toHaveBeenCalledWith({ day: '3' });
  });

  it('goes back to Hoy when opened directly, with no history (NUTRI-105)', async () => {
    render(<NutritionDetail />);

    fireEvent.press(screen.getByRole('button', { name: 'Atrás' }));

    expect(mockReplace).toHaveBeenCalledWith('/(app)/plan');
    // Let the pending loads settle.
    await waitFor(() => expect(mockReplace).toHaveBeenCalledTimes(1));
    await act(async () => {});
  });

  beforeEach(() => {
    jest.clearAllMocks();
    mockParams = { id: 'n1' };
    mockGetNutritionPlan.mockResolvedValue(plan);
    mockListRecipes.mockResolvedValue([
      { id: 'r1', name: 'Ensalada de pollo', kcal: 850, image_url: null },
      { id: 'r3', name: 'Tortilla de espinacas', kcal: 500, image_url: null },
    ]);
    mockSubstitute.mockResolvedValue({ substitution_id: 'sub1' });
  });

  it('shows the macros and the meals of the day', async () => {
    render(<NutritionDetail />);

    expect(await screen.findByText('Comidas de la semana')).toBeOnTheScreen();
    expect(ringText()).toBe('1 750 / 2 340');
    expect(screen.getByLabelText('Proteína: 95 de 150 gramos')).toBeOnTheScreen();
    expect(screen.getByText('Ensalada de pollo')).toBeOnTheScreen();
    expect(screen.getByText('Fermentado')).toBeOnTheScreen();
  });

  it('opens on today with a seven-day selector labelled by weekday', async () => {
    render(<NutritionDetail />);

    await screen.findByText('Comidas de la semana');
    for (const initial of ['L', 'M', 'X', 'J', 'V', 'S', 'D']) expect(screen.getByText(initial)).toBeOnTheScreen();

    const today = screen.getByRole('tab', { name: 'miércoles 21 de octubre, hoy' });
    expect(today).toBeSelected();
    expect(screen.getByRole('tab', { name: 'viernes 23 de octubre' })).not.toBeSelected();
    expect(screen.getByText('Comida · 14:00')).toBeOnTheScreen();
    expect(screen.getByText('Cena · 21:00')).toBeOnTheScreen();
    expect(screen.queryByText('Gachas de avena')).toBeNull();
  });

  it('opens on the plan day passed by a Hoy row (NUTRI-111)', async () => {
    mockParams = { id: 'n1', day: '5' };
    render(<NutritionDetail />);

    expect(await screen.findByText('Gachas de avena')).toBeOnTheScreen();
    expect(screen.getByRole('tab', { name: 'viernes 23 de octubre' })).toBeSelected();
    expect(screen.queryByText('Ensalada de pollo')).toBeNull();
  });

  it('shows the meals and kcal of the day picked in the selector', async () => {
    render(<NutritionDetail />);

    fireEvent.press(await screen.findByRole('tab', { name: 'viernes 23 de octubre' }));

    expect(screen.getByRole('tab', { name: 'viernes 23 de octubre' })).toBeSelected();
    expect(screen.getByRole('tab', { name: 'miércoles 21 de octubre, hoy' })).not.toBeSelected();
    expect(screen.getByText('Gachas de avena')).toBeOnTheScreen();
    expect(screen.getByText('Desayuno · 8:00')).toBeOnTheScreen();
    expect(screen.queryByText('Ensalada de pollo')).toBeNull();
    expect(ringText()).toBe('450 / 2 340');

    fireEvent.press(screen.getByRole('tab', { name: 'sábado 24 de octubre' }));
    expect(screen.getByText('No hay comidas planificadas este día.')).toBeOnTheScreen();
  });

  it('reopens on today and refetches the plan when the screen regains focus', async () => {
    render(<NutritionDetail />);

    fireEvent.press(await screen.findByRole('tab', { name: 'sábado 24 de octubre' }));
    expect(screen.getByRole('tab', { name: 'sábado 24 de octubre' })).toBeSelected();
    expect(mockGetNutritionPlan).toHaveBeenCalledTimes(1);

    // Back on Hoy the meal schedule changed; then «Calorías de hoy» again.
    mockGetNutritionPlan.mockResolvedValue({
      ...plan,
      meals: plan.meals.map((meal) => (meal.id === 'm1' ? { ...meal, time: '13:30' } : meal)),
    });
    await mockFocusAgain();

    expect(await screen.findByText('Comida · 13:30')).toBeOnTheScreen();
    expect(mockGetNutritionPlan).toHaveBeenCalledTimes(2);
    expect(mockGetNutritionPlan).toHaveBeenLastCalledWith('n1');
    expect(screen.getByRole('tab', { name: 'miércoles 21 de octubre, hoy' })).toBeSelected();
    expect(screen.getByRole('tab', { name: 'sábado 24 de octubre' })).not.toBeSelected();
    expect(ringText()).toBe('1 750 / 2 340');
  });

  it('starts on day 1 when the week is over', async () => {
    mockGetNutritionPlan.mockResolvedValue({ ...plan, today_day: null, period: 'finished' });
    render(<NutritionDetail />);

    expect(await screen.findByRole('tab', { name: 'lunes 19 de octubre' })).toBeSelected();
    expect(screen.getByText('No hay comidas planificadas este día.')).toBeOnTheScreen();
  });

  it('still renders a legacy plan without starts_on, on day 1 (NUTRI-023)', async () => {
    mockGetNutritionPlan.mockResolvedValue({
      ...plan,
      starts_on: null,
      ends_on: null,
      today_day: null,
      period: null,
      days: [],
      meals: plan.meals.map((meal) => ({ ...meal, day: 1, date: null })),
    });
    render(<NutritionDetail />);

    expect(await screen.findByText('Ensalada de pollo')).toBeOnTheScreen();
    expect(screen.getByText('Gachas de avena')).toBeOnTheScreen();
  });

  it('changes a meal and reloads the plan', async () => {
    render(<NutritionDetail />);

    fireEvent.press((await screen.findAllByText('Cambiar'))[0]);
    fireEvent.press(await screen.findByText('Tortilla de espinacas'));
    fireEvent.press(screen.getByText('No me gusta'));
    fireEvent.press(screen.getByText('Confirmar cambio'));

    await waitFor(() => expect(mockSubstitute).toHaveBeenCalledWith('m1', { recipe_id: 'r3', reason: 'disliked' }));
    expect(mockGetNutritionPlan).toHaveBeenCalledTimes(2);    // B37: it says the change is done.
    expect(await screen.findByText('Comida cambiada. Ya la tienes en tu plan.')).toBeOnTheScreen();
  });

  it('says the change is done when coming back from the recipe, once (B37)', async () => {
    announceChange('meal');
    render(<NutritionDetail />);

    expect(await screen.findByText('Comida cambiada. Ya la tienes en tu plan.')).toBeOnTheScreen();
    await mockFocusAgain();
    expect(screen.queryByText('Comida cambiada. Ya la tienes en tu plan.')).toBeNull();
  });

  it('names each «Cambiar» after its meal, keeps numbers with their unit and lists the days as tabs (B40, B44)', async () => {
    render(<NutritionDetail />);

    expect(await screen.findByRole('button', { name: 'Cambiar Ensalada de pollo' })).toBeOnTheScreen();
    expect(screen.getByLabelText('Elige el día del plan').props.accessibilityRole).toBe('tablist');
    expect(screen.getAllByRole('tab').length).toBeGreaterThan(1);
    // A non-breaking space binds each number to its unit.
    // (identity normalizer: the default one turns it into a plain space).
    const raw = { normalizer: (text: string) => text };
    expect(screen.getAllByText(/\d\u00a0kcal · \d+\u00a0gramos de proteína/, raw).length).toBeGreaterThan(0);
  });

  describe('marking meals as done (NUTRI-024)', () => {
    const target = { kcal: 2_340, protein: 150, carbs: 240, fat: 70 };
    const zero = { kcal: 0, protein: 0, carbs: 0, fat: 0 };
    const withIntake = {
      ...plan,
      intake_by_day: [
        { day: 1, consumed: { kcal: 400, protein: 20, carbs: 50, fat: 10 }, target },
        { day: 3, consumed: zero, target },
      ],
    };
    const kcalOf = (value: string) => `${value} de 2 340 kcal consumidas`;

    it('paints the consumed kcal of today from intake_by_day', async () => {
      mockGetNutritionPlan.mockResolvedValue(withIntake);
      render(<NutritionDetail />);

      expect(await screen.findByLabelText(kcalOf('0'))).toBeOnTheScreen();
      expect(ringText()).toBe('0 / 2 340');
      expect(screen.getByText('Consumidas · kcal')).toBeOnTheScreen();
      expect(screen.getByLabelText('Proteína: 0 de 150 gramos')).toBeOnTheScreen();
    });

    it('paints the intake of the day picked in the selector', async () => {
      mockGetNutritionPlan.mockResolvedValue(withIntake);
      render(<NutritionDetail />);

      fireEvent.press(await screen.findByRole('tab', { name: 'lunes 19 de octubre' }));

      expect(screen.getByLabelText(kcalOf('400'))).toBeOnTheScreen();
      expect(screen.getByLabelText('Proteína: 20 de 150 gramos')).toBeOnTheScreen();
    });

    it('toggles a meal and updates the header with the API intake', async () => {
      mockGetNutritionPlan.mockResolvedValue(withIntake);
      mockCompleteMeal.mockResolvedValue({
        meal_id: 'm1',
        completed: true,
        completed_at: '2026-12-16T10:00:00Z',
        intake: { day: 3, consumed: { kcal: 850, protein: 45, carbs: 80, fat: 25 }, target },
      });
      render(<NutritionDetail />);

      const check = await screen.findByRole('checkbox', { name: 'Comida · 14:00: Ensalada de pollo' });
      fireEvent.press(check);

      expect(screen.getByRole('checkbox', { name: 'Comida · 14:00: Ensalada de pollo' })).toBeChecked();
      await waitFor(() => expect(mockCompleteMeal).toHaveBeenCalledWith('m1'));
      await waitFor(() => expect(ringText()).toBe('850 / 2 340'));
      expect(screen.getByLabelText(kcalOf('850'))).toBeOnTheScreen();
      expect(screen.getByLabelText('Proteína: 45 de 150 gramos')).toBeOnTheScreen();
    });

    it('unmarks a meal that was saved as done', async () => {
      mockGetNutritionPlan.mockResolvedValue({
        ...withIntake,
        meals: [{ ...plan.meals[0], completed: true, completed_at: '2026-12-16T10:00:00Z' }, ...plan.meals.slice(1)],
        intake_by_day: [{ day: 3, consumed: { kcal: 850, protein: 45, carbs: 80, fat: 25 }, target }],
      });
      mockUncompleteMeal.mockResolvedValue({
        meal_id: 'm1',
        completed: false,
        completed_at: null,
        intake: { day: 3, consumed: zero, target },
      });
      render(<NutritionDetail />);

      const check = await screen.findByRole('checkbox', { name: 'Comida · 14:00: Ensalada de pollo' });
      expect(check).toBeChecked();
      expect(ringText()).toBe('850 / 2 340');

      fireEvent.press(check);

      await waitFor(() => expect(mockUncompleteMeal).toHaveBeenCalledWith('m1'));
      await waitFor(() => expect(ringText()).toBe('0 / 2 340'));
      expect(screen.getByRole('checkbox', { name: 'Comida · 14:00: Ensalada de pollo' })).not.toBeChecked();
    });

    it('rolls back the check and keeps the header when the API fails', async () => {
      mockGetNutritionPlan.mockResolvedValue(withIntake);
      mockCompleteMeal.mockRejectedValue(new Error('offline'));
      render(<NutritionDetail />);

      fireEvent.press(await screen.findByRole('checkbox', { name: 'Cena · 21:00: Salmón con verduras' }));

      expect(
        await screen.findByText('No pudimos guardar el cambio. Revisa tu conexión e inténtalo de nuevo.'),
      ).toBeOnTheScreen();
      expect(screen.getByRole('checkbox', { name: 'Cena · 21:00: Salmón con verduras' })).not.toBeChecked();
      expect(ringText()).toBe('0 / 2 340');
    });
  });

  it('shows coach notes, served kcal and no «Cambiar» on a locked meal (NUTRI-054)', async () => {
    mockGetNutritionPlan.mockResolvedValue({
      ...plan,
      meals: [
        {
          ...plan.meals[0],
          origin: 'coach',
          notes: 'Sin salsa.',
          servings: '1.5',
          kcal: 1275,
          allow_substitutions: false,
        },
      ],
    });

    render(<NutritionDetail />);

    expect(await screen.findByText('De tu entrenador')).toBeOnTheScreen();
    expect(screen.getByText('Notas de tu entrenador')).toBeOnTheScreen();
    expect(screen.getByText('Sin salsa.')).toBeOnTheScreen();
    expect(screen.getByText(/1 275\skcal · 1,5\sraciones/)).toBeOnTheScreen();
    expect(screen.getByText('La receta de esta comida no se puede cambiar.')).toBeOnTheScreen();
    expect(screen.queryByText('Cambiar')).toBeNull();
  });

  it('shows the server message when a meal substitution is refused (NUTRI-054)', async () => {
    mockSubstitute.mockRejectedValue(new ApiError(422, 'Esta comida está fijada'));
    render(<NutritionDetail />);

    fireEvent.press((await screen.findAllByText('Cambiar'))[0]);
    fireEvent.press(await screen.findByText('Tortilla de espinacas'));
    fireEvent.press(screen.getByText('Confirmar cambio'));

    expect(await screen.findByText('Esta comida está fijada')).toBeOnTheScreen();
  });

  describe('loading, error and missing states (NUTRI-112)', () => {
    it('keeps the header and shows a skeleton while the plan loads', async () => {
      mockGetNutritionPlan.mockReturnValue(new Promise(() => {}));
      render(<NutritionDetail />);

      expect(screen.getByText('Comidas de la semana')).toBeOnTheScreen();
      expect(screen.getByLabelText('Cargando…')).toBeOnTheScreen();
      expect(screen.queryByText('Este plan de comidas ya no existe')).toBeNull();
      await act(async () => {});
    });

    it('shows an error with Reintentar on a server failure, not «not found» (B38)', async () => {
      mockGetNutritionPlan.mockRejectedValueOnce(new ApiError(500, 'boom'));
      render(<NutritionDetail />);

      expect(await screen.findByText('No hemos podido cargar esto')).toBeOnTheScreen();
      expect(screen.queryByText('Este plan de comidas ya no existe')).toBeNull();
      expect(screen.queryByText('Cambiar')).toBeNull();

      fireEvent.press(screen.getByRole('button', { name: 'Reintentar' }));

      expect(await screen.findByText('Ensalada de pollo')).toBeOnTheScreen();
      expect(mockGetNutritionPlan).toHaveBeenCalledTimes(2);
    });

    it('says to check the connection when offline', async () => {
      mockGetNutritionPlan.mockRejectedValue(new ApiError(0, 'x', 'offline'));
      render(<NutritionDetail />);

      expect(await screen.findByText('Sin conexión')).toBeOnTheScreen();
      expect(screen.getByRole('button', { name: 'Reintentar' })).toBeOnTheScreen();
    });

    it('says the plan no longer exists on a 404 and leads back to Hoy', async () => {
      mockGetNutritionPlan.mockRejectedValue(new ApiError(404, 'x'));
      render(<NutritionDetail />);

      expect(await screen.findByText('Este plan de comidas ya no existe')).toBeOnTheScreen();
      expect(screen.queryByRole('button', { name: 'Reintentar' })).toBeNull();

      fireEvent.press(screen.getByRole('button', { name: 'Volver a Hoy' }));
      expect(mockReplace).toHaveBeenCalledWith('/(app)/plan');
    });

    it('keeps the plan on screen when a refresh on focus fails', async () => {
      render(<NutritionDetail />);
      await screen.findByText('Ensalada de pollo');

      mockGetNutritionPlan.mockRejectedValue(new ApiError(0, 'x', 'offline'));
      await mockFocusAgain();

      expect(screen.getByText('Ensalada de pollo')).toBeOnTheScreen();
      expect(screen.queryByText('Sin conexión')).toBeNull();
    });
  });

  it('puts the done check on the right of the meal, as in the training screen (B39)', async () => {
    render(<NutritionDetail />);
    await screen.findByText('Ensalada de pollo');

    const tree = JSON.stringify(screen.toJSON());
    expect(tree.indexOf('Ver receta: Ensalada de pollo')).toBeGreaterThan(-1);
    expect(tree.indexOf('"Comida · 14:00: Ensalada de pollo"')).toBeGreaterThan(
      tree.indexOf('Ver receta: Ensalada de pollo'),
    );
  });

  it('shows diet tags as static Tags and leaves out meal-slot tags (B41)', async () => {
    mockGetNutritionPlan.mockResolvedValue({
      ...plan,
      meals: [{ ...plan.meals[0], recipe: { ...plan.meals[0].recipe, tags: ['fermented', 'snack', 'lunch'] } }],
    });
    render(<NutritionDetail />);

    await screen.findByText('Ensalada de pollo');
    expect(screen.UNSAFE_getAllByType(Tag).map((tag) => tag.props.label)).toEqual(['Fermentado']);
    expect(screen.queryByText('Merienda')).toBeNull();
  });

  it('offers only alternatives that fit the meal slot (B43)', async () => {
    mockListRecipes.mockResolvedValue([
      { id: 'r1', name: 'Ensalada de pollo', kcal: 850, tags: ['lunch'], image_url: null },
      { id: 'r3', name: 'Tortilla de espinacas', kcal: 500, tags: ['lunch', 'dinner'], image_url: null },
      { id: 'r4', name: 'Tostada con tomate', kcal: 300, tags: ['breakfast'], image_url: null },
      { id: 'r6', name: 'Bol de quinoa', kcal: 600, tags: ['vegan'], image_url: null },
    ]);
    render(<NutritionDetail />);

    fireEvent.press((await screen.findAllByText('Cambiar'))[0]);

    expect(await screen.findByText('Tortilla de espinacas')).toBeOnTheScreen();
    expect(screen.getByText('Bol de quinoa')).toBeOnTheScreen();
    expect(screen.queryByText('Tostada con tomate')).toBeNull();
  });

  it('says the alternatives did not load and retries, instead of «no alternatives»', async () => {
    mockListRecipes.mockRejectedValueOnce(new ApiError(0, 'Sin red', 'offline'));
    render(<NutritionDetail />);

    fireEvent.press((await screen.findAllByText('Cambiar'))[0]);

    expect(await screen.findByLabelText('No pudimos cargar las alternativas. Sin red')).toBeOnTheScreen();
    expect(screen.queryByText('No hay alternativas disponibles.')).toBeNull();
    expect(screen.queryByText('Cambiar comida')).toBeNull();

    fireEvent.press(screen.getByRole('button', { name: 'Reintentar' }));

    expect(await screen.findByText('Tortilla de espinacas')).toBeOnTheScreen();
    expect(screen.queryByLabelText('No pudimos cargar las alternativas. Sin red')).toBeNull();
  });

  it('says what to do when a change fails on the server', async () => {
    // The client turns any 5xx into this message; the body is never shown.
    mockSubstitute.mockRejectedValue(new ApiError(500, 'Algo no ha ido bien por nuestra parte. Inténtalo dentro de un rato.'));
    render(<NutritionDetail />);

    fireEvent.press((await screen.findAllByText('Cambiar'))[0]);
    fireEvent.press(await screen.findByText('Tortilla de espinacas'));
    fireEvent.press(screen.getByText('Confirmar cambio'));

    expect(await screen.findByText('Algo no ha ido bien por nuestra parte. Inténtalo dentro de un rato.')).toBeOnTheScreen();
  });
});
