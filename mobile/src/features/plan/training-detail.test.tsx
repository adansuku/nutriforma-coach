import React from 'react';
import { fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import TrainingDetail from '@/app/(app)/training/[id]';
import * as exercisesApi from '@/api/exercises';
import * as plansApi from '@/api/plans';
import * as substitutionsApi from '@/api/substitutions';

jest.mock('expo-router', () => ({
  useLocalSearchParams: () => ({ id: 't1', sessionId: 's1' }),
  useRouter: () => ({ back: jest.fn() }),
}));
jest.mock('@/api/plans');
jest.mock('@/api/exercises');
jest.mock('@/api/substitutions');

const mockGetTrainingPlan = plansApi.getTrainingPlan as jest.Mock;
const mockListExercises = exercisesApi.listExercises as jest.Mock;
const mockSubstitute = substitutionsApi.substituteExercise as jest.Mock;

const session = {
  id: 's1',
  day: 1,
  type: 'strength',
  duration_minutes: 45,
  exercises: [
    {
      session_exercise_id: 'se1',
      exercise: { id: 'e1', name: 'Sentadilla', muscle_group: 'legs', equipment: 'gym', type: 'strength', image_url: null },
      sets: 4,
      reps: '8',
      rpe: 6,
      rest_seconds: 90,
    },
    {
      session_exercise_id: 'se2',
      exercise: { id: 'e2', name: 'Remo', muscle_group: 'back', equipment: 'gym', type: 'strength', image_url: null },
      sets: 3,
      reps: '10',
      rpe: 8,
      rest_seconds: 60,
    },
  ],
};

const plan = { id: 't1', starts_on: '2026-10-19', week: 1, status: 'active', sessions: [session] };

describe('Training detail', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockGetTrainingPlan.mockResolvedValue(plan);
    mockListExercises.mockResolvedValue([
      { id: 'e1', name: 'Sentadilla', equipment: 'gym', image_url: null },
      { id: 'e3', name: 'Prensa', equipment: 'gym', image_url: null },
    ]);
    mockSubstitute.mockResolvedValue({ substitution_id: 'sub1' });
  });

  it('shows the session metrics and the numbered exercises', async () => {
    render(<TrainingDetail />);

    expect(await screen.findByText('Fuerza')).toBeOnTheScreen();
    expect(screen.getByText('45 min · 2 ejercicios')).toBeOnTheScreen();
    expect(screen.getByText('Moderada')).toBeOnTheScreen();
    expect(screen.getByText('Gimnasio')).toBeOnTheScreen();
    expect(screen.getByText('Sentadilla')).toBeOnTheScreen();
    expect(screen.getByText('4 × 8 · descanso 90 s')).toBeOnTheScreen();
    expect(screen.getByText('¿Te molesta algo? Toca Cambiar.')).toBeOnTheScreen();
  });

  it('changes an exercise with a reason and reloads the plan', async () => {
    render(<TrainingDetail />);

    fireEvent.press((await screen.findAllByText('Cambiar'))[0]);
    fireEvent.press(await screen.findByText('Prensa'));
    fireEvent.press(screen.getByText('No me gusta'));
    fireEvent.press(screen.getByText('Confirmar cambio'));

    await waitFor(() =>
      expect(mockSubstitute).toHaveBeenCalledWith('se1', { exercise_id: 'e3', reason: 'disliked' }),
    );
    expect(mockGetTrainingPlan).toHaveBeenCalledTimes(2);

    // Reopening starts clean: confirm without choosing does nothing.
    fireEvent.press((await screen.findAllByText('Cambiar'))[0]);
    await screen.findByText('Prensa');
    fireEvent.press(screen.getByText('Confirmar cambio'));
    expect(mockSubstitute).toHaveBeenCalledTimes(1);
  });

  it('shows a run session without inventing intensity or material', async () => {
    mockGetTrainingPlan.mockResolvedValue({
      ...plan,
      sessions: [{ id: 's1', day: 1, type: 'run', duration_minutes: null, exercises: [] }],
    });

    render(<TrainingDetail />);

    expect(await screen.findByText('Carrera')).toBeOnTheScreen();
    expect(screen.getByText('Sesión continua, sin ejercicios pautados.')).toBeOnTheScreen();
    expect(screen.queryByText('Suave')).toBeNull();
    expect(screen.queryByText('0 min')).toBeNull();
    expect(screen.getAllByText('—').length).toBeGreaterThanOrEqual(3);
  });
});
