import React from 'react';
import { act, fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import MealTimesScreen from '@/app/(app)/meal-times';
import { ApiError } from '@/api/client';
import * as profileApi from '@/api/profile';

// Focus runs the effect on mount; `mockFocusAgain` replays it as expo-router
// does when the user comes back to the already-mounted screen.
let mockFocusCallback: (() => void) | null = null;
const mockFocusAgain = () => act(async () => { mockFocusCallback?.(); });
jest.mock('expo-router', () => ({
  useRouter: () => ({ back: jest.fn() }),
  useFocusEffect: (callback: () => void) => {
    mockFocusCallback = callback;
    jest.requireActual('react').useEffect(callback, [callback]);
  },
}));
jest.mock('@/api/profile');

const mockGetProfile = profileApi.getProfile as jest.Mock;
const mockUpdateMealTimes = profileApi.updateMealTimes as jest.Mock;

const mealTimes = { breakfast: '08:00', lunch: '14:00', snack: '17:30', dinner: '21:00' };

describe('Meal times screen (NUTRI-023)', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockGetProfile.mockResolvedValue({ id: 'p1', meal_times: mealTimes });
  });

  it('prefills the four times from the profile', async () => {
    render(<MealTimesScreen />);

    expect(await screen.findByText('Horario de comidas')).toBeOnTheScreen();
    expect(screen.getByLabelText('Desayuno')).toHaveDisplayValue('08:00');
    expect(screen.getByLabelText('Comida')).toHaveDisplayValue('14:00');
    expect(screen.getByLabelText('Merienda')).toHaveDisplayValue('17:30');
    expect(screen.getByLabelText('Cena')).toHaveDisplayValue('21:00');
  });

  it('saves only the changed slots, normalised', async () => {
    mockUpdateMealTimes.mockResolvedValue({ id: 'p1', meal_times: { ...mealTimes, dinner: '20:30', breakfast: '07:30' } });
    render(<MealTimesScreen />);

    fireEvent.changeText(await screen.findByLabelText('Cena'), '20:30');
    fireEvent.changeText(screen.getByLabelText('Desayuno'), '7:30');
    fireEvent.press(screen.getByText('Guardar horario'));

    await waitFor(() =>
      expect(mockUpdateMealTimes).toHaveBeenCalledWith({ breakfast: '07:30', dinner: '20:30' }),
    );
    expect(await screen.findByText('Horario guardado. Tus comidas ya siguen este orden.')).toBeOnTheScreen();
    expect(screen.getByLabelText('Desayuno')).toHaveDisplayValue('07:30');
  });

  it('blocks an invalid time with an inline message', async () => {
    render(<MealTimesScreen />);

    fireEvent.changeText(await screen.findByLabelText('Cena'), '25:00');
    fireEvent.press(screen.getByText('Guardar horario'));

    expect(await screen.findByText('Escribe la hora como 08:00, entre 00:00 y 23:59.')).toBeOnTheScreen();
    expect(mockUpdateMealTimes).not.toHaveBeenCalled();

    fireEvent.changeText(screen.getByLabelText('Cena'), '21:15');
    expect(screen.queryByText('Escribe la hora como 08:00, entre 00:00 y 23:59.')).toBeNull();
  });

  it('starts empty on a profile without meal_times and flags every slot on save', async () => {
    mockGetProfile.mockResolvedValue({ id: 'p1' });
    render(<MealTimesScreen />);

    expect(await screen.findByLabelText('Desayuno')).toHaveDisplayValue('');
    fireEvent.press(screen.getByText('Guardar horario'));

    expect(await screen.findAllByText('Escribe la hora como 08:00, entre 00:00 y 23:59.')).toHaveLength(4);
    expect(mockUpdateMealTimes).not.toHaveBeenCalled();
  });

  it('accepts a dotted time and sends it as HH:MM', async () => {
    mockUpdateMealTimes.mockResolvedValue({ id: 'p1', meal_times: { ...mealTimes, snack: '18:00' } });
    render(<MealTimesScreen />);

    fireEvent.changeText(await screen.findByLabelText('Merienda'), ' 18.00 ');
    fireEvent.press(screen.getByText('Guardar horario'));

    await waitFor(() => expect(mockUpdateMealTimes).toHaveBeenCalledWith({ snack: '18:00' }));
  });

  it('does not store untouched defaults: saving without changes skips the API', async () => {
    render(<MealTimesScreen />);

    fireEvent.changeText(await screen.findByLabelText('Desayuno'), '8:00');
    fireEvent.press(screen.getByText('Guardar horario'));

    expect(await screen.findByText('Horario guardado. Tus comidas ya siguen este orden.')).toBeOnTheScreen();
    expect(screen.getByLabelText('Desayuno')).toHaveDisplayValue('08:00');
    expect(mockUpdateMealTimes).not.toHaveBeenCalled();
  });

  it('compares the next save against the schedule just saved', async () => {
    mockUpdateMealTimes
      .mockResolvedValueOnce({ id: 'p1', meal_times: { ...mealTimes, dinner: '20:30' } })
      .mockResolvedValueOnce({ id: 'p1', meal_times: { ...mealTimes, dinner: '20:30', lunch: '13:30' } });
    render(<MealTimesScreen />);

    fireEvent.changeText(await screen.findByLabelText('Cena'), '20:30');
    fireEvent.press(screen.getByText('Guardar horario'));
    await screen.findByText('Horario guardado. Tus comidas ya siguen este orden.');

    fireEvent.changeText(screen.getByLabelText('Comida'), '13:30');
    fireEvent.press(screen.getByText('Guardar horario'));

    await waitFor(() => expect(mockUpdateMealTimes).toHaveBeenCalledTimes(2));
    expect(mockUpdateMealTimes).toHaveBeenLastCalledWith({ lunch: '13:30' });
  });

  it('reloads the profile and drops the stale notice when the screen regains focus', async () => {
    render(<MealTimesScreen />);

    fireEvent.changeText(await screen.findByLabelText('Cena'), '20:00');
    fireEvent.press(screen.getByText('Guardar horario'));
    expect(await screen.findByText('Horario guardado. Tus comidas ya siguen este orden.')).toBeOnTheScreen();

    mockGetProfile.mockResolvedValue({ id: 'p1', meal_times: { ...mealTimes, dinner: '22:00' } });
    await mockFocusAgain();

    await waitFor(() => expect(screen.getByLabelText('Cena')).toHaveDisplayValue('22:00'));
    expect(mockGetProfile).toHaveBeenCalledTimes(2);
    expect(screen.queryByText('Horario guardado. Tus comidas ya siguen este orden.')).toBeNull();
  });

  it('puts the «:» in while typing digits on a number pad (A49)', async () => {
    render(<MealTimesScreen />);

    const field = await screen.findByLabelText('Cena');
    expect(field.props.keyboardType).toBe('number-pad');
    fireEvent.changeText(field, '2');
    fireEvent.changeText(field, '213');
    expect(screen.getByLabelText('Cena')).toHaveDisplayValue('21:3');
    fireEvent.changeText(field, '2130');
    expect(screen.getByLabelText('Cena')).toHaveDisplayValue('21:30');
  });

  it('keeps unsaved times when the screen regains focus and says so (A38)', async () => {
    render(<MealTimesScreen />);

    fireEvent.changeText(await screen.findByLabelText('Cena'), '2130');
    expect(screen.getByText('Tienes cambios sin guardar.')).toBeOnTheScreen();

    mockGetProfile.mockResolvedValue({ id: 'p1', meal_times: { ...mealTimes, lunch: '13:30' } });
    await mockFocusAgain();

    await waitFor(() => expect(mockGetProfile).toHaveBeenCalledTimes(2));
    // The typed time stays; a slot not touched shows the fresh value.
    expect(screen.getByLabelText('Comida')).toHaveDisplayValue('13:30');
    expect(screen.getByLabelText('Cena')).toHaveDisplayValue('21:30');
    expect(screen.getByText('Tienes cambios sin guardar.')).toBeOnTheScreen();

    mockUpdateMealTimes.mockResolvedValue({ id: 'p1', meal_times: { ...mealTimes, lunch: '13:30', dinner: '21:30' } });
    fireEvent.press(screen.getByText('Guardar horario'));
    // Only the typed slot is sent: compared against the fresh schedule.
    await waitFor(() => expect(mockUpdateMealTimes).toHaveBeenCalledWith({ dinner: '21:30' }));
    expect(await screen.findByText('Horario guardado. Tus comidas ya siguen este orden.')).toBeOnTheScreen();
    expect(screen.queryByText('Tienes cambios sin guardar.')).toBeNull();
  });

  it('shows the API message on a 422', async () => {
    mockUpdateMealTimes.mockRejectedValue(new ApiError(422, 'La hora de la cena no es válida'));
    render(<MealTimesScreen />);

    fireEvent.changeText(await screen.findByLabelText('Cena'), '20:30');
    fireEvent.press(screen.getByText('Guardar horario'));

    expect(await screen.findByText('La hora de la cena no es válida')).toBeOnTheScreen();
    expect(screen.queryByText('Horario guardado. Tus comidas ya siguen este orden.')).toBeNull();
  });

  it('shows a generic message on other failures', async () => {
    mockUpdateMealTimes.mockRejectedValue(new Error('offline'));
    render(<MealTimesScreen />);

    fireEvent.changeText(await screen.findByLabelText('Cena'), '20:30');
    fireEvent.press(screen.getByText('Guardar horario'));

    expect(await screen.findByText('No pudimos guardar el horario. Inténtalo de nuevo.')).toBeOnTheScreen();
  });

  it('offers a retry when the profile cannot be loaded', async () => {
    mockGetProfile.mockRejectedValueOnce(new Error('offline'));
    render(<MealTimesScreen />);

    fireEvent.press(await screen.findByText('Reintentar'));

    expect(await screen.findByLabelText('Desayuno')).toHaveDisplayValue('08:00');
    expect(mockGetProfile).toHaveBeenCalledTimes(2);
  });

  it('shows a skeleton under the header while loading and no save button', () => {
    mockGetProfile.mockReturnValue(new Promise(() => {}));
    render(<MealTimesScreen />);

    expect(screen.getByLabelText('Cargando…')).toBeOnTheScreen();
    expect(screen.getByText('Horario de comidas')).toBeOnTheScreen();
    expect(screen.queryByText('Guardar horario')).toBeNull();
  });

  it('tells the offline user to check the connection, without the form', async () => {
    mockGetProfile.mockRejectedValue(new ApiError(0, 'offline', 'offline'));
    render(<MealTimesScreen />);

    expect(await screen.findByText('Sin conexión')).toBeOnTheScreen();
    expect(screen.queryByText('Guardar horario')).toBeNull();
  });

  it('puts the invalid message on the field itself (A48)', async () => {
    render(<MealTimesScreen />);

    fireEvent.changeText(await screen.findByLabelText('Cena'), '25:00');
    fireEvent.press(screen.getByText('Guardar horario'));

    await waitFor(() =>
      expect(screen.getByLabelText('Cena')).toHaveProp('accessibilityHint', 'Escribe la hora como 08:00, entre 00:00 y 23:59.'),
    );
  });
});
