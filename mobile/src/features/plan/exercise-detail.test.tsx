import React from 'react';
import { Linking } from 'react-native';
import { fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import ExerciseDetail from '@/app/(app)/exercise/[id]';
import { ApiError } from '@/api/client';
import * as exercisesApi from '@/api/exercises';
import * as substitutionsApi from '@/api/substitutions';
import { takeChange } from '@/features/plan/change-notice';

let mockParams: Record<string, string> = {};
const mockBack = jest.fn();
jest.mock('expo-router', () => ({
  useLocalSearchParams: () => mockParams,
  useFocusEffect: (callback: () => void) => {
    jest.requireActual('react').useEffect(callback, [callback]);
  },
  useRouter: () => ({ back: mockBack, replace: jest.fn(), canGoBack: () => true }),
}));
jest.mock('@/api/exercises');
jest.mock('@/api/substitutions');

const mockGetExercise = exercisesApi.getExercise as jest.Mock;
const mockListExercises = exercisesApi.listExercises as jest.Mock;
const mockSubstitute = substitutionsApi.substituteExercise as jest.Mock;

const exercise = {
  id: 'e1',
  name: 'Sentadilla',
  type: 'strength',
  muscle_group: 'legs',
  equipment: 'gym',
  sport: null,
  level: 'beginner',
  metrics: ['sets', 'reps'],
  video_url: 'https://video.test/squat',
  image_url: null,
  instructions: 'Pies al ancho de hombros\nBaja con la espalda recta\n\nSube empujando el suelo',
};

// The whole prescription of the session row, as `encodeDose` sends it (B33).
const dose = JSON.stringify({
  sets: 4,
  reps: '8',
  rest_seconds: 90,
  prescription: [
    { key: 'weight_kg', label: 'Peso (kg)', value: '60' },
    { key: 'rir', label: 'RIR', value: '4' },
  ],
});

describe('Exercise detail', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockParams = { id: 'e1', sessionExerciseId: 'se1', dose, allowChange: 'true' };
    mockGetExercise.mockResolvedValue(exercise);
    mockListExercises.mockResolvedValue([
      { id: 'e1', name: 'Sentadilla', equipment: 'gym', image_url: null },
      { id: 'e3', name: 'Prensa', equipment: 'gym', image_url: null },
    ]);
    mockSubstitute.mockResolvedValue({ substitution_id: 's1' });
    jest.spyOn(Linking, 'openURL').mockResolvedValue(true);
  });

  it('shows muscle, material, today prescription and numbered steps', async () => {
    render(<ExerciseDetail />);

    expect(await screen.findByText('Sentadilla')).toBeOnTheScreen();
    expect(mockGetExercise).toHaveBeenCalledWith('e1');
    expect(screen.getByText('Piernas')).toBeOnTheScreen();
    expect(screen.getByText('Gimnasio')).toBeOnTheScreen();
    expect(screen.getByLabelText('Tu pauta: 4 × 8 · 60 kg')).toBeOnTheScreen();
    expect(screen.getByLabelText('Descanso: 90 s')).toBeOnTheScreen();
    expect(screen.getByLabelText('Repeticiones en reserva: 4')).toBeOnTheScreen();
    expect(screen.getByText('Pies al ancho de hombros')).toBeOnTheScreen();
    expect(screen.getByText('Sube empujando el suelo')).toBeOnTheScreen();
    expect(screen.getAllByText(/^[123]$/)).toHaveLength(3);
  });

  it('opens the video with Linking', async () => {
    render(<ExerciseDetail />);

    fireEvent.press(await screen.findByText('Ver vídeo'));

    expect(Linking.openURL).toHaveBeenCalledWith('https://video.test/squat');
  });

  it('has no video button and an empty-steps text when there is neither', async () => {
    mockGetExercise.mockResolvedValue({ ...exercise, video_url: null, instructions: null });
    render(<ExerciseDetail />);

    expect(await screen.findByText('Sin instrucciones todavía.')).toBeOnTheScreen();
    expect(screen.queryByText('Ver vídeo')).toBeNull();
  });

  it('shows not found with a way back on a 404', async () => {
    mockGetExercise.mockRejectedValue(new ApiError(404, 'x'));
    render(<ExerciseDetail />);

    expect(await screen.findByText('No encontramos este ejercicio.')).toBeOnTheScreen();
    expect(screen.queryByText('Reintentar')).toBeNull();
    fireEvent.press(screen.getByText('Volver al entreno'));
    expect(mockBack).toHaveBeenCalled();
  });

  it('shows a skeleton while loading', () => {
    mockGetExercise.mockReturnValue(new Promise(() => {}));
    render(<ExerciseDetail />);

    expect(screen.getByLabelText('Cargando…')).toBeOnTheScreen();
  });

  it('shows an error with Reintentar on a server failure, not «no existe» (B36)', async () => {
    mockGetExercise.mockRejectedValueOnce(new ApiError(500, 'boom'));
    render(<ExerciseDetail />);

    expect(await screen.findByText('No hemos podido cargar esto')).toBeOnTheScreen();
    expect(screen.queryByText('No encontramos este ejercicio.')).toBeNull();

    fireEvent.press(screen.getByText('Reintentar'));

    expect(await screen.findByText('Sentadilla')).toBeOnTheScreen();
  });

  it('shows the offline variant without connection', async () => {
    mockGetExercise.mockRejectedValue(new ApiError(0, 'offline', 'offline'));
    render(<ExerciseDetail />);

    expect(await screen.findByText('Sin conexión')).toBeOnTheScreen();
  });

  it('shows the facts without a prescription when opened from the catalog', async () => {
    mockParams = { id: 'e1' };
    render(<ExerciseDetail />);

    expect(await screen.findByText('Piernas')).toBeOnTheScreen();
    expect(screen.queryByText('Tu pauta')).toBeNull();
    expect(screen.queryByText('Cambiar')).toBeNull();
  });

  it('ignores a malformed prescription param', async () => {
    mockParams = { ...mockParams, dose: '{not json' };
    render(<ExerciseDetail />);

    expect(await screen.findByText('Piernas')).toBeOnTheScreen();
    expect(screen.queryByText('Tu pauta')).toBeNull();
  });

  it('shows an error with Reintentar when the alternatives fail (B31)', async () => {
    mockListExercises.mockRejectedValueOnce(new ApiError(0, 'offline', 'offline'));
    render(<ExerciseDetail />);

    fireEvent.press(await screen.findByText('Cambiar'));

    expect(await screen.findByText('No pudimos cargar las alternativas')).toBeOnTheScreen();
    expect(screen.queryByText('No hay alternativas disponibles')).toBeNull();
    fireEvent.press(screen.getByText('Reintentar'));
    expect(await screen.findByText('Prensa')).toBeOnTheScreen();
  });

  it('changes the exercise and goes back', async () => {
    render(<ExerciseDetail />);

    fireEvent.press(await screen.findByText('Cambiar'));
    fireEvent.press(await screen.findByText('Prensa'));
    fireEvent.press(screen.getByText('Confirmar cambio'));

    await waitFor(() =>
      expect(mockSubstitute).toHaveBeenCalledWith('se1', { exercise_id: 'e3', reason: undefined }),
    );
    expect(mockListExercises).toHaveBeenCalledWith({ alternative_to: 'e1' });
    await waitFor(() => expect(mockBack).toHaveBeenCalled());
    // The session it returns to says so (B37).
    expect(takeChange('exercise')).toBe(true);
  });

  it('hides Cambiar when substitutions are not allowed', async () => {
    mockParams = { ...mockParams, allowChange: 'false' };
    render(<ExerciseDetail />);

    await screen.findByText('Sentadilla');
    expect(screen.queryByText('Cambiar')).toBeNull();
  });

  it('does not show the previous exercise while another one loads', async () => {
    const view = render(<ExerciseDetail />);
    await screen.findByText('Sentadilla');

    mockParams = { ...mockParams, id: 'e3', sessionExerciseId: 'se2' };
    mockGetExercise.mockReturnValue(new Promise(() => {}));
    view.rerender(<ExerciseDetail />);

    expect(mockGetExercise).toHaveBeenLastCalledWith('e3');
    expect(screen.queryByText('Sentadilla')).toBeNull();
  });

  it('offers no video for a link that is not a web address', async () => {
    mockGetExercise.mockResolvedValue({ ...exercise, video_url: 'javascript:alert(1)' });
    render(<ExerciseDetail />);

    await screen.findByText('Sentadilla');
    expect(screen.queryByText('Ver vídeo')).toBeNull();
  });
});
