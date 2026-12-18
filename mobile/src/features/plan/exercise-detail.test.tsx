import React from 'react';
import { Linking } from 'react-native';
import { fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import ExerciseDetail from '@/app/(app)/exercise/[id]';
import { ApiError } from '@/api/client';
import * as exercisesApi from '@/api/exercises';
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

describe('Exercise detail', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockParams = { id: 'e1', sessionExerciseId: 'se1', sets: '4', reps: '8', allowChange: 'true' };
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
    expect(screen.getByText('4 × 8')).toBeOnTheScreen();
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

  it('shows not found when the exercise cannot be loaded', async () => {
    mockGetExercise.mockRejectedValue(new ApiError(404, 'x'));
    render(<ExerciseDetail />);

    expect(await screen.findByText('No encontramos este ejercicio.')).toBeOnTheScreen();
  });

  it('changes the exercise and goes back', async () => {
    render(<ExerciseDetail />);

    fireEvent.press(await screen.findByText('Cambiar'));
    fireEvent.press(await screen.findByText('Prensa'));
    fireEvent.press(screen.getByText('Confirmar cambio'));

    await waitFor(() =>
      expect(mockSubstitute).toHaveBeenCalledWith('se1', { exercise_id: 'e3', reason: undefined }),
    );
    expect(mockListExercises).toHaveBeenCalledWith({ muscle_group: 'legs' });
    await waitFor(() => expect(mockBack).toHaveBeenCalled());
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
