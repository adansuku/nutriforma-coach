import React from 'react';
import { act, fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import TrainingDetail from '@/app/(app)/training/[id]';
import * as completionsApi from '@/api/completions';
import * as exercisesApi from '@/api/exercises';
import * as plansApi from '@/api/plans';
import * as substitutionsApi from '@/api/substitutions';

const mockReplace = jest.fn();
jest.mock('expo-router', () => ({
  useLocalSearchParams: () => ({ id: 't1', sessionId: 's1' }),
  useRouter: () => ({ back: jest.fn(), replace: mockReplace, canGoBack: () => false }),
}));
jest.mock('@/api/plans');
jest.mock('@/api/exercises');
jest.mock('@/api/substitutions');
jest.mock('@/api/completions');

const mockGetTrainingPlan = plansApi.getTrainingPlan as jest.Mock;
const mockListExercises = exercisesApi.listExercises as jest.Mock;
const mockSubstitute = substitutionsApi.substituteExercise as jest.Mock;
const mockCompleteExercise = completionsApi.completeExercise as jest.Mock;
const mockUncompleteExercise = completionsApi.uncompleteExercise as jest.Mock;
const mockCompleteSession = completionsApi.completeSession as jest.Mock;
const mockUncompleteSession = completionsApi.uncompleteSession as jest.Mock;

const AT = '2026-12-16T10:00:00Z';

// Echoes the backend: the exercise state plus the session state it implies.
function exerciseAnswer(id: string, completed: boolean, sessionCompleted = false) {
  return {
    session_exercise_id: id,
    completed,
    completed_at: completed ? AT : null,
    session: { id: 's1', completed: sessionCompleted, completed_at: sessionCompleted ? AT : null },
  };
}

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
  it('goes back to Hoy when opened directly, with no history (NUTRI-105)', async () => {
    render(<TrainingDetail />);

    fireEvent.press(screen.getByRole('button', { name: 'Atrás' }));

    expect(mockReplace).toHaveBeenCalledWith('/(app)/plan');
    // Let the pending loads settle.
    await waitFor(() => expect(mockReplace).toHaveBeenCalledTimes(1));
    await act(async () => {});
  });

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

  describe('marking as done (NUTRI-024)', () => {
    it('marks an exercise with its check and keeps the session open', async () => {
      mockCompleteExercise.mockResolvedValue(exerciseAnswer('se1', true));
      render(<TrainingDetail />);

      const check = await screen.findByRole('checkbox', { name: 'Sentadilla' });
      expect(check).not.toBeChecked();
      expect(screen.getByText('0 de 2 ejercicios hechos')).toBeOnTheScreen();

      fireEvent.press(check);

      expect(screen.getByRole('checkbox', { name: 'Sentadilla' })).toBeChecked();
      await waitFor(() => expect(mockCompleteExercise).toHaveBeenCalledWith('se1'));
      expect(await screen.findByText('1 de 2 ejercicios hechos')).toBeOnTheScreen();
      expect(screen.queryByText('Entreno completado')).toBeNull();
    });

    it('walks the session with «Siguiente» and completes it from the response', async () => {
      mockCompleteExercise
        .mockResolvedValueOnce(exerciseAnswer('se1', true))
        .mockResolvedValueOnce(exerciseAnswer('se2', true, true));
      render(<TrainingDetail />);

      fireEvent.press(await screen.findByText('Siguiente: Remo'));
      await waitFor(() => expect(mockCompleteExercise).toHaveBeenCalledWith('se1'));
      expect(screen.getByRole('checkbox', { name: 'Sentadilla' })).toBeChecked();

      fireEvent.press(await screen.findByText('Terminar: Remo'));
      await waitFor(() => expect(mockCompleteExercise).toHaveBeenCalledWith('se2'));

      expect(await screen.findByText('Entreno completado')).toBeOnTheScreen();
      expect(screen.queryByText(/^Siguiente:/)).toBeNull();
      expect(mockCompleteSession).not.toHaveBeenCalled();
    });

    it('rolls the check back and warns when the API fails', async () => {
      mockCompleteExercise.mockRejectedValue(new Error('offline'));
      render(<TrainingDetail />);

      fireEvent.press(await screen.findByRole('checkbox', { name: 'Sentadilla' }));

      expect(
        await screen.findByText('No pudimos guardar el cambio. Revisa tu conexión e inténtalo de nuevo.'),
      ).toBeOnTheScreen();
      expect(screen.getByRole('checkbox', { name: 'Sentadilla' })).not.toBeChecked();
      expect(screen.getByText('Siguiente: Remo')).toBeOnTheScreen();
    });

    it('ignores a second tap while the first is in flight', async () => {
      let resolve: (value: unknown) => void = () => {};
      mockCompleteExercise.mockReturnValue(new Promise((done) => { resolve = done; }));
      render(<TrainingDetail />);

      const check = await screen.findByRole('checkbox', { name: 'Sentadilla' });
      fireEvent.press(check);
      fireEvent.press(screen.getByRole('checkbox', { name: 'Sentadilla' }));

      expect(mockCompleteExercise).toHaveBeenCalledTimes(1);
      expect(mockUncompleteExercise).not.toHaveBeenCalled();
      await act(async () => resolve(exerciseAnswer('se1', true)));
      expect(screen.getByRole('checkbox', { name: 'Sentadilla' })).toBeChecked();
    });

    it('unmarks an exercise and reopens the session when the backend says so', async () => {
      mockGetTrainingPlan.mockResolvedValue({
        ...plan,
        sessions: [
          {
            ...session,
            completed: true,
            completed_at: AT,
            exercises: session.exercises.map((item) => ({ ...item, completed: true, completed_at: AT })),
          },
        ],
      });
      mockUncompleteExercise.mockResolvedValue(exerciseAnswer('se2', false, false));
      render(<TrainingDetail />);

      expect(await screen.findByText('Entreno completado')).toBeOnTheScreen();
      fireEvent.press(screen.getByRole('checkbox', { name: 'Remo' }));

      await waitFor(() => expect(mockUncompleteExercise).toHaveBeenCalledWith('se2'));
      expect(await screen.findByText('Terminar: Remo')).toBeOnTheScreen();
      expect(screen.queryByText('Entreno completado')).toBeNull();
    });

    it('paints the saved state when the screen is (re)opened', async () => {
      mockGetTrainingPlan.mockResolvedValue({
        ...plan,
        sessions: [
          {
            ...session,
            completed: false,
            completed_at: null,
            exercises: [{ ...session.exercises[0], completed: true, completed_at: AT }, session.exercises[1]],
          },
        ],
      });
      render(<TrainingDetail />);

      expect(await screen.findByRole('checkbox', { name: 'Sentadilla' })).toBeChecked();
      expect(screen.getByRole('checkbox', { name: 'Remo' })).not.toBeChecked();
      expect(screen.getByText('Ahora')).toBeOnTheScreen();
      expect(screen.getByText('Terminar: Remo')).toBeOnTheScreen();
    });

    it('marks a session without exercises by hand and can undo it', async () => {
      mockGetTrainingPlan.mockResolvedValue({
        ...plan,
        sessions: [{ id: 's1', day: 1, type: 'run', duration_minutes: 30, exercises: [] }],
      });
      mockCompleteSession.mockResolvedValue({ session_id: 's1', completed: true, completed_at: AT });
      mockUncompleteSession.mockResolvedValue({ session_id: 's1', completed: false, completed_at: null });
      render(<TrainingDetail />);

      fireEvent.press(await screen.findByText('Marcar entreno como hecho'));
      await waitFor(() => expect(mockCompleteSession).toHaveBeenCalledWith('s1'));
      expect(await screen.findByText('Entreno completado')).toBeOnTheScreen();

      fireEvent.press(screen.getByText('Desmarcar entreno'));
      await waitFor(() => expect(mockUncompleteSession).toHaveBeenCalledWith('s1'));
      expect(await screen.findByText('Marcar entreno como hecho')).toBeOnTheScreen();
    });

    it('rolls back a manual session mark on failure', async () => {
      mockGetTrainingPlan.mockResolvedValue({
        ...plan,
        sessions: [{ id: 's1', day: 1, type: 'run', duration_minutes: 30, exercises: [] }],
      });
      mockCompleteSession.mockRejectedValue(new Error('offline'));
      render(<TrainingDetail />);

      fireEvent.press(await screen.findByText('Marcar entreno como hecho'));

      expect(
        await screen.findByText('No pudimos guardar el cambio. Revisa tu conexión e inténtalo de nuevo.'),
      ).toBeOnTheScreen();
      expect(screen.getByText('Marcar entreno como hecho')).toBeOnTheScreen();
      expect(screen.queryByText('Entreno completado')).toBeNull();
    });
  });
});
