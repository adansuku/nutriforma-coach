import React from 'react';
import { StyleSheet, Text, View } from 'react-native';
import { act, fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import TrainingDetail from '@/app/(app)/training/[id]';
import * as completionsApi from '@/api/completions';
import { ApiError } from '@/api/client';
import * as exercisesApi from '@/api/exercises';
import * as feedbackApi from '@/api/feedback';
import * as plansApi from '@/api/plans';
import * as substitutionsApi from '@/api/substitutions';
import * as Reanimated from 'react-native-reanimated';
import { Colors } from '@/constants/theme';
import { announceChange } from '@/features/plan/change-notice';

const mockReplace = jest.fn();
const mockPush = jest.fn();
const mockSetParams = jest.fn();
let mockParams: Record<string, string> = { id: 't1', sessionId: 's1' };
jest.mock('expo-router', () => ({
  useLocalSearchParams: () => mockParams,
  useRouter: () => ({
    back: jest.fn(),
    replace: mockReplace,
    push: mockPush,
    setParams: mockSetParams,
    canGoBack: () => false,
  }),
  useFocusEffect: (callback: () => void) => {
    jest.requireActual('react').useEffect(callback, [callback]);
  },
}));
jest.mock('@/api/plans');
jest.mock('@/api/exercises');
jest.mock('@/api/substitutions');
jest.mock('@/api/completions');
jest.mock('@/api/feedback');

const mockGetTrainingPlan = plansApi.getTrainingPlan as jest.Mock;
const mockListExercises = exercisesApi.listExercises as jest.Mock;
const mockSubstitute = substitutionsApi.substituteExercise as jest.Mock;
const mockCompleteExercise = completionsApi.completeExercise as jest.Mock;
const mockUncompleteExercise = completionsApi.uncompleteExercise as jest.Mock;
const mockCompleteSession = completionsApi.completeSession as jest.Mock;
const mockUncompleteSession = completionsApi.uncompleteSession as jest.Mock;

const mockSaveFeedback = feedbackApi.saveSessionFeedback as jest.Mock;
const mockDeleteFeedback = feedbackApi.deleteSessionFeedback as jest.Mock;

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
    mockParams = { id: 't1', sessionId: 's1' };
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
    expect(screen.getByText('45 min')).toBeOnTheScreen();
    expect(screen.queryByText('45 min · 2 ejercicios')).toBeNull();
    expect(screen.queryByText('Qué hacer')).toBeNull();
    expect(screen.queryByText('Notas')).toBeNull();
    expect(screen.getByText('Moderada')).toBeOnTheScreen();
    expect(screen.getByText('Gimnasio')).toBeOnTheScreen();
    expect(screen.getByText('Sentadilla')).toBeOnTheScreen();
    // Volume big, the rest in plain language in its own line (B23).
    expect(screen.getByText('4 × 8')).toBeOnTheScreen();
    expect(screen.getByText('Descanso 90 s')).toBeOnTheScreen();
    expect(screen.getByText('0 de 2 ejercicios hechos')).toBeOnTheScreen();
    expect(screen.getByText('¿Te molesta algo? Toca Cambiar.')).toBeOnTheScreen();
  });

  it('opens the exercise detail with the prescription of the row', async () => {
    render(<TrainingDetail />);

    fireEvent.press((await screen.findAllByRole('link', { name: 'Ver cómo: Sentadilla' }))[0]);

    expect(mockPush).toHaveBeenCalledWith({
      pathname: '/(app)/exercise/[id]',
      params: {
        id: 'e1',
        sessionExerciseId: 'se1',
        // The whole prescription travels, not only sets × reps (B33).
        dose: JSON.stringify({ sets: 4, reps: '8', rest_seconds: 90, prescription: [] }),
        allowChange: 'true',
      },
    });
  });

  it('changes an exercise with a reason and reloads the plan', async () => {
    render(<TrainingDetail />);

    fireEvent.press((await screen.findAllByText('Cambiar'))[0]);
    fireEvent.press(await screen.findByText('Prensa'));
    expect(mockListExercises).toHaveBeenCalledWith({ alternative_to: 'e1' });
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

  it('shows no empty tile for a run session without data', async () => {
    mockGetTrainingPlan.mockResolvedValue({
      ...plan,
      sessions: [{ id: 's1', day: 1, type: 'run', duration_minutes: null, exercises: [], guide: null }],
    });

    render(<TrainingDetail />);

    expect(await screen.findByText('Carrera')).toBeOnTheScreen();
    expect(screen.getByText('Esta sesión no tiene ejercicios pautados.')).toBeOnTheScreen();
    for (const label of ['Duración', 'Intensidad', 'Material', '—', '0 min']) {
      expect(screen.queryByText(label)).toBeNull();
    }
  });

  describe('week navigation (NUTRI-111)', () => {
    // Backend calendar: Monday 19 to Sunday 25; today is Wednesday (day 3).
    const week = {
      ...plan,
      ends_on: '2026-10-25',
      today_day: 3,
      period: 'current',
      sessions: [
        { ...session, id: 's1', day: 1, date: '2026-10-19' },
        { id: 's2', day: 3, date: '2026-10-21', type: 'run', duration_minutes: 30, exercises: [] },
        { id: 's3', day: 5, date: '2026-10-23', type: 'mobility', name: 'Movilidad suave', duration_minutes: 20, exercises: [] },
      ],
    };

    beforeEach(() => mockGetTrainingPlan.mockResolvedValue(week));

    it('titles a session of another day with its day (B18)', async () => {
      render(<TrainingDetail />);

      expect(await screen.findByRole('header', { name: 'Entreno del lunes 19' })).toBeOnTheScreen();
      expect(screen.queryByText('Entreno de hoy')).toBeNull();
    });

    it('keeps «Entreno de hoy» for today\'s session', async () => {
      mockParams = { id: 't1', sessionId: 's2' };
      render(<TrainingDetail />);

      expect(await screen.findByRole('header', { name: 'Entreno de hoy' })).toBeOnTheScreen();
    });

    it('lists the sessions of the week and switches in place (B54)', async () => {
      render(<TrainingDetail />);

      const first = await screen.findByRole('button', { name: 'lunes 19 · Fuerza' });
      expect(first).toBeSelected();
      expect(screen.getByRole('button', { name: 'Hoy · Carrera' })).not.toBeSelected();
      fireEvent.press(screen.getByRole('button', { name: 'viernes 23 · Movilidad suave' }));

      // Replaces the param: no new history entry, no push.
      expect(mockSetParams).toHaveBeenCalledWith({ sessionId: 's3' });
      expect(mockPush).not.toHaveBeenCalled();

      mockParams = { id: 't1', sessionId: 's3' };
      screen.rerender(<TrainingDetail />);
      expect(screen.getByRole('button', { name: 'viernes 23 · Movilidad suave' })).toBeSelected();
      expect(screen.getByRole('header', { name: 'Entreno del viernes 23' })).toBeOnTheScreen();
    });

    it('hides the selector when the week has a single session', async () => {
      mockGetTrainingPlan.mockResolvedValue({ ...week, sessions: [week.sessions[0]] });
      render(<TrainingDetail />);

      await screen.findByText('Sentadilla');
      expect(screen.queryByRole('button', { name: /lunes 19 · / })).toBeNull();
    });
  });

  describe('run session guide (NUTRI-107)', () => {
    const guide = {
      kind: 'quality',
      provisional: true,
      summary: 'Series para ganar ritmo.',
      intensity: { label: 'Alta', zone: 'Z4', rpe_min: 7, rpe_max: 8, description: 'Te cuesta hablar.' },
      blocks: [
        { key: 'warmup', title: 'Calentamiento', minutes: 15, description: 'Trote suave.' },
        { key: 'main', title: 'Parte principal', minutes: 35, description: '6 series de 3 min.' },
        { key: 'cooldown', title: 'Vuelta a la calma', minutes: 10, description: 'Trote muy suave.' },
      ],
    };
    const run = { id: 's1', day: 1, type: 'run_quality', duration_minutes: 60, exercises: [], guide };
    const load = (changes: object = {}) =>
      mockGetTrainingPlan.mockResolvedValue({ ...plan, sessions: [{ ...run, ...changes }] });

    it('explains the intensity and lists the three blocks in order', async () => {
      load();

      render(<TrainingDetail />);

      expect(await screen.findByText('Series para ganar ritmo.')).toBeOnTheScreen();
      expect(screen.getByText('Carrera de calidad')).toBeOnTheScreen();
      expect(screen.getByText('Alta · Z4')).toBeOnTheScreen();
      expect(screen.getByText('Esfuerzo 7-8 de 10')).toBeOnTheScreen();
      expect(screen.getByText('Te cuesta hablar.')).toBeOnTheScreen();
      expect(
        screen.getAllByText(/^(Calentamiento|Parte principal|Vuelta a la calma)$/).map((node) => node.props.children),
      ).toEqual(['Calentamiento', 'Parte principal', 'Vuelta a la calma']);
      for (const text of ['15 min', '35 min', '10 min', '6 series de 3 min.']) {
        expect(screen.getByText(text)).toBeOnTheScreen();
      }
      // The duration appears once, in its tile.
      expect(screen.getAllByText('60 min')).toHaveLength(1);
      expect(screen.queryByText('Material')).toBeNull();
      expect(screen.queryByText('—')).toBeNull();
      expect(screen.queryByText('Esta sesión no tiene ejercicios pautados.')).toBeNull();
    });

    it('writes a single effort value when both ends match', async () => {
      load({ guide: { ...guide, intensity: { ...guide.intensity, rpe_min: 7, rpe_max: 7 } } });

      render(<TrainingDetail />);

      expect(await screen.findByText('Esfuerzo 7 de 10')).toBeOnTheScreen();
    });

    it('uses the session name as the title and shows its notes', async () => {
      load({ name: 'Series en cuesta', notes: 'Busca una pendiente suave.' });

      render(<TrainingDetail />);

      expect(await screen.findByText('Series en cuesta')).toBeOnTheScreen();
      expect(screen.queryByText('Carrera de calidad')).toBeNull();
      expect(screen.getByText('Busca una pendiente suave.')).toBeOnTheScreen();
    });

    it('shows the notes instead of the empty message when there is no guide', async () => {
      load({ guide: null, notes: 'Rodaje por el parque.' });

      render(<TrainingDetail />);

      expect(await screen.findByText('Rodaje por el parque.')).toBeOnTheScreen();
      expect(screen.queryByText('Esta sesión no tiene ejercicios pautados.')).toBeNull();
      expect(screen.queryByText('Intensidad')).toBeNull();
    });
    // A coach can add notes and exercises to an engine run; the API then sends no guide.
    it('shows the notes together with the exercises a coach prescribed', async () => {
      load({ guide: null, notes: 'Antes de correr.', exercises: session.exercises });

      render(<TrainingDetail />);

      expect(await screen.findByText('Antes de correr.')).toBeOnTheScreen();
      expect(screen.getByText('Sentadilla')).toBeOnTheScreen();
      expect(screen.queryByText('Qué hacer')).toBeNull();
    });

    it('treats blank notes and a blank name as missing', async () => {
      load({ guide: null, notes: '  ', name: '  ' });

      render(<TrainingDetail />);

      expect(await screen.findByText('Esta sesión no tiene ejercicios pautados.')).toBeOnTheScreen();
      expect(screen.getByText('Carrera de calidad')).toBeOnTheScreen();
      expect(screen.queryByText('Notas')).toBeNull();
    });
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
      // Exercises done, session still open (it closes from the API answer).
      mockGetTrainingPlan.mockResolvedValue({
        ...plan,
        sessions: [
          {
            ...session,
            exercises: session.exercises.map((item) => ({ ...item, completed: true, completed_at: AT })),
          },
        ],
      });
      mockUncompleteExercise.mockResolvedValue(exerciseAnswer('se2', false, false));
      render(<TrainingDetail />);

      expect(await screen.findByText('Marcar entreno como hecho')).toBeOnTheScreen();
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

    it('puts the done state, the rating and «Desmarcar» above the exercises (B21)', async () => {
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
      render(<TrainingDetail />);

      await screen.findByText('Entreno completado');
      const texts = screen.UNSAFE_getAllByType(Text).map((node) => String(node.props.children));
      const at = (text: string) => texts.indexOf(text);
      expect(at('Entreno completado')).toBeLessThan(at('¿Cómo ha ido?'));
      expect(at('¿Cómo ha ido?')).toBeLessThan(at('Desmarcar entreno'));
      expect(at('Desmarcar entreno')).toBeLessThan(at('Ejercicios'));
      // No fixed footer: nothing is pending.
      expect(screen.queryByText('No la he hecho')).toBeNull();
      expect(screen.queryByText('Marcar entreno como hecho')).toBeNull();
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

  describe('coach plan and feedback (NUTRI-054)', () => {
    const coach = { ...session, origin: 'coach', allow_substitutions: true, skipped: false, feedback: null };
    const load = (changes: object = {}) =>
      mockGetTrainingPlan.mockResolvedValue({ ...plan, sessions: [{ ...coach, ...changes }] });
    const done = {
      completed: true,
      completed_at: AT,
      exercises: session.exercises.map((item) => ({ ...item, completed: true, completed_at: AT })),
    };
    const answer = (changes: object) => ({
      session_id: 's1',
      completed: false,
      completed_at: null,
      skipped: false,
      feedback: null,
      ...changes,
    });

    it('shows the coach tag, notes and prescription', async () => {
      load({
        notes: 'Calienta bien.',
        exercises: [
          {
            ...session.exercises[0],
            notes: 'Baja despacio.',
            prescription: [{ key: 'rpe', label: 'RPE', value: '6' }],
          },
          { ...session.exercises[1], reps: null, prescription: [{ key: 'sets', label: 'Series', value: '3' }] },
        ],
      });
      render(<TrainingDetail />);

      expect(await screen.findByText('De tu entrenador')).toBeOnTheScreen();
      expect(screen.getByText('Notas de tu entrenador')).toBeOnTheScreen();
      expect(screen.getByText('Calienta bien.')).toBeOnTheScreen();
      expect(screen.getByText(/Baja despacio\./)).toBeOnTheScreen();
      // Plain language, never the coach panel labels (B23).
      expect(screen.getByText('Descanso 90 s · Esfuerzo 6/10')).toBeOnTheScreen();
      expect(screen.queryByText(/RPE/)).toBeNull();
      expect(screen.getByText('3 series')).toBeOnTheScreen();
      expect(screen.getByText('Descanso 60 s')).toBeOnTheScreen();
    });

    it('hides «Cambiar» with a hint when the session is locked', async () => {
      load({ allow_substitutions: false });
      render(<TrainingDetail />);

      expect(await screen.findByText(/están fijados/)).toBeOnTheScreen();
      expect(screen.queryByText('Cambiar')).toBeNull();
    });

    it('shows the server message when a substitution is refused', async () => {
      load();
      mockSubstitute.mockRejectedValue(new ApiError(422, 'Tu entrenador no permite este cambio'));
      render(<TrainingDetail />);

      fireEvent.press((await screen.findAllByText('Cambiar'))[0]);
      fireEvent.press(await screen.findByText('Prensa'));
      fireEvent.press(screen.getByText('Confirmar cambio'));

      expect(await screen.findByText('Tu entrenador no permite este cambio')).toBeOnTheScreen();
    });

    it('saves RPE and comment of a done session', async () => {
      load(done);
      mockSaveFeedback.mockResolvedValue(
        answer({ completed: true, completed_at: AT, feedback: { rpe: 7, comment: 'Duro' } }),
      );
      render(<TrainingDetail />);

      fireEvent.press(await screen.findByRole('radio', { name: '7 de 10, Duro' }));
      expect(screen.getByRole('radio', { name: '7 de 10, Duro' })).toBeChecked();
      fireEvent.changeText(screen.getByLabelText('Comentario (opcional)'), ' Duro ');
      fireEvent.press(screen.getByText('Guardar valoración'));

      expect(await screen.findByText('Guardado')).toBeOnTheScreen();
      expect(mockSaveFeedback).toHaveBeenCalledWith('s1', { status: 'done', rpe: 7, comment: 'Duro' });
    });

    it('shows the error and keeps what was typed when saving fails', async () => {
      load(done);
      mockSaveFeedback.mockRejectedValue(new ApiError(422, 'El comentario es demasiado largo'));
      render(<TrainingDetail />);

      fireEvent.changeText(await screen.findByLabelText('Comentario (opcional)'), 'x');
      fireEvent.press(screen.getByText('Guardar valoración'));

      expect(await screen.findByText('El comentario es demasiado largo')).toBeOnTheScreen();
      expect(screen.getByDisplayValue('x')).toBeOnTheScreen();
      expect(screen.queryByText('Guardado')).toBeNull();
    });

    it('keeps the comment and clears the RPE after unmarking', async () => {
      mockGetTrainingPlan.mockResolvedValue({
        ...plan,
        sessions: [{ ...coach, completed: true, exercises: [], feedback: { rpe: 8, comment: 'Bien' } }],
      });
      mockUncompleteSession.mockResolvedValue({ session_id: 's1', completed: false, completed_at: null });
      mockCompleteSession.mockResolvedValue({ session_id: 's1', completed: true, completed_at: AT });
      render(<TrainingDetail />);

      expect(await screen.findByRole('radio', { name: '8 de 10, Duro' })).toBeChecked();
      fireEvent.press(screen.getByText('Desmarcar entreno'));
      // B29: the saved rating would be lost, so it asks first.
      expect(screen.getByText('¿Desmarcar el entreno?')).toBeOnTheScreen();
      expect(mockUncompleteSession).not.toHaveBeenCalled();
      fireEvent.press(screen.getByRole('button', { name: 'Desmarcar' }));
      fireEvent.press(await screen.findByText('Marcar entreno como hecho'));

      expect(await screen.findByDisplayValue('Bien')).toBeOnTheScreen();
      expect(screen.getByRole('radio', { name: '8 de 10, Duro' })).not.toBeChecked();
    });

    it('keeps the session done when the unmark confirmation is cancelled (B29)', async () => {
      mockGetTrainingPlan.mockResolvedValue({
        ...plan,
        sessions: [{ ...coach, completed: true, exercises: [], feedback: { rpe: 8, comment: null } }],
      });
      render(<TrainingDetail />);

      fireEvent.press(await screen.findByText('Desmarcar entreno'));
      expect(screen.getByText('Se borrará la valoración del esfuerzo que guardaste.')).toBeOnTheScreen();
      fireEvent.press(screen.getByRole('button', { name: 'Cancelar' }));

      expect(screen.queryByText('¿Desmarcar el entreno?')).toBeNull();
      expect(screen.getByText('Desmarcar entreno')).toBeOnTheScreen();
      expect(mockUncompleteSession).not.toHaveBeenCalled();
    });

    it('skips a pending session with a comment and undoes it', async () => {
      load();
      mockSaveFeedback.mockResolvedValue(answer({ skipped: true, feedback: { rpe: null, comment: 'Gripe' } }));
      mockDeleteFeedback.mockResolvedValue(answer({}));
      render(<TrainingDetail />);

      fireEvent.press(await screen.findByText('No la he hecho'));
      fireEvent.changeText(screen.getByLabelText('Comentario (opcional)'), 'Gripe');
      fireEvent.press(screen.getByText('Marcar como no hecha'));

      expect(await screen.findByText('Marcada como no hecha')).toBeOnTheScreen();
      expect(screen.getByText('Gripe')).toBeOnTheScreen();
      expect(mockSaveFeedback).toHaveBeenCalledWith('s1', { status: 'skipped', comment: 'Gripe' });

      fireEvent.press(await screen.findByText('Deshacer'));
      expect(await screen.findByText('No la he hecho')).toBeOnTheScreen();
      expect(mockDeleteFeedback).toHaveBeenCalledWith('s1');
    });

    it('rolls a failed skip back and keeps the comment', async () => {
      load();
      mockSaveFeedback.mockRejectedValue(new Error('offline'));
      render(<TrainingDetail />);

      fireEvent.press(await screen.findByText('No la he hecho'));
      fireEvent.changeText(screen.getByLabelText('Comentario (opcional)'), 'Gripe');
      fireEvent.press(screen.getByText('Marcar como no hecha'));

      expect(await screen.findByText(/No pudimos guardar el cambio/)).toBeOnTheScreen();
      expect(screen.getByDisplayValue('Gripe')).toBeOnTheScreen();
      expect(screen.queryByText('Marcada como no hecha')).toBeNull();
    });

    it('seeds the skip form from the saved comment, not from an old draft', async () => {
      load({ feedback: { rpe: null, comment: 'Guardado antes' } });
      render(<TrainingDetail />);

      fireEvent.press(await screen.findByText('No la he hecho'));
      fireEvent.changeText(screen.getByLabelText('Comentario (opcional)'), 'Borrador viejo');
      fireEvent.press(screen.getByText('Cancelar'));
      fireEvent.press(await screen.findByText('No la he hecho'));

      expect(screen.getByDisplayValue('Guardado antes')).toBeOnTheScreen();
    });
  });
});

describe('Training detail states (NUTRI-112)', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockParams = { id: 't1', sessionId: 's1' };
    mockGetTrainingPlan.mockResolvedValue(plan);
    mockListExercises.mockResolvedValue([
      { id: 'e1', name: 'Sentadilla', equipment: 'gym', image_url: null },
      { id: 'e3', name: 'Prensa', equipment: 'gym', image_url: null },
    ]);
  });

  const withSession = (changes: object) =>
    mockGetTrainingPlan.mockResolvedValue({ ...plan, sessions: [{ ...session, ...changes }] });

  it('shows a skeleton while the plan loads, never a blank screen', () => {
    mockGetTrainingPlan.mockReturnValue(new Promise(() => {}));
    render(<TrainingDetail />);

    expect(screen.getByLabelText('Cargando…')).toBeOnTheScreen();
    expect(screen.queryByText('No encontramos este entreno.')).toBeNull();
  });

  it('shows an error with Reintentar on a server failure, not «no existe» (B16)', async () => {
    mockGetTrainingPlan.mockRejectedValueOnce(new ApiError(500, 'boom'));
    render(<TrainingDetail />);

    expect(await screen.findByText('No hemos podido cargar esto')).toBeOnTheScreen();
    expect(screen.queryByText('No encontramos este entreno.')).toBeNull();

    fireEvent.press(screen.getByText('Reintentar'));

    expect(await screen.findByText('Sentadilla')).toBeOnTheScreen();
    expect(mockGetTrainingPlan).toHaveBeenCalledTimes(2);
  });

  it('tells apart having no connection', async () => {
    mockGetTrainingPlan.mockRejectedValue(new ApiError(0, 'offline', 'offline'));
    render(<TrainingDetail />);

    expect(await screen.findByText('Sin conexión')).toBeOnTheScreen();
    expect(screen.getByText('Reintentar')).toBeOnTheScreen();
  });

  it('does not keep the previous plan when another plan opens on the mounted route', async () => {
    // The route stays mounted in the Tabs: a new week's plan only changes the params.
    const view = render(<TrainingDetail />);
    await screen.findByText('Sentadilla');

    mockParams = { id: 't2', sessionId: 's9' };
    mockGetTrainingPlan.mockRejectedValue(new ApiError(0, 'offline', 'offline'));
    view.rerender(<TrainingDetail />);

    expect(screen.queryByText('No encontramos este entreno.')).toBeNull();
    expect(screen.queryByText('Sentadilla')).toBeNull();
    expect(await screen.findByText('Sin conexión')).toBeOnTheScreen();
    expect(screen.getByText('Reintentar')).toBeOnTheScreen();
    expect(mockGetTrainingPlan).toHaveBeenLastCalledWith('t2');
  });

  it('says the session does not exist on a 404, without Reintentar', async () => {
    mockGetTrainingPlan.mockRejectedValue(new ApiError(404, 'not found'));
    render(<TrainingDetail />);

    expect(await screen.findByText('No encontramos este entreno.')).toBeOnTheScreen();
    expect(screen.queryByText('Reintentar')).toBeNull();
  });

  it('shows «Sesión completada» and no «Ahora» for a done session (B19, B20)', async () => {
    // Completing the session does not mark its exercises in the backend.
    withSession({ completed: true, completed_at: AT });
    render(<TrainingDetail />);

    expect(await screen.findByText('Sesión completada')).toBeOnTheScreen();
    expect(screen.queryByText(/de 2 ejercicios hechos/)).toBeNull();
    expect(screen.queryByText('Ahora')).toBeNull();
    expect(screen.queryByText('Cambiar')).toBeNull();
    const check = screen.getByRole('checkbox', { name: 'Sentadilla' });
    expect(check).toBeChecked();
    expect(check).toBeDisabled();
  });

  it('has no «Ahora», «Cambiar» or active checks in a skipped session (B19)', async () => {
    withSession({ skipped: true, feedback: { rpe: null, comment: 'Gripe' } });
    render(<TrainingDetail />);

    expect(await screen.findByText('Marcada como no hecha')).toBeOnTheScreen();
    expect(screen.queryByText('Ahora')).toBeNull();
    expect(screen.queryByText('Cambiar')).toBeNull();
    expect(screen.queryByText('¿Te molesta algo? Toca Cambiar.')).toBeNull();
    expect(screen.getByRole('checkbox', { name: 'Remo' })).toBeDisabled();
  });

  it('shows an error with Reintentar when the alternatives fail (B31)', async () => {
    mockListExercises.mockRejectedValueOnce(new ApiError(500, 'boom'));
    render(<TrainingDetail />);

    fireEvent.press((await screen.findAllByText('Cambiar'))[0]);

    expect(await screen.findByText('No pudimos cargar las alternativas')).toBeOnTheScreen();
    expect(screen.queryByText('No hay alternativas disponibles')).toBeNull();

    fireEvent.press(screen.getByText('Reintentar'));

    expect(await screen.findByText('Prensa')).toBeOnTheScreen();
  });

  it('puts the weight next to sets × reps in plain language (B49)', async () => {
    withSession({
      exercises: [
        {
          ...session.exercises[0],
          reps: '5-6',
          rest_seconds: 120,
          prescription: [
            { key: 'weight_kg', label: 'Peso (kg)', value: '60' },
            { key: 'rir', label: 'RIR', value: '2' },
          ],
        },
      ],
    });
    render(<TrainingDetail />);

    expect(await screen.findByText('4 × 5-6 · 60 kg')).toBeOnTheScreen();
    expect(screen.getByText('Descanso 120 s · Deja 2 en reserva')).toBeOnTheScreen();
    expect(screen.getByText('0 de 1 ejercicio hecho')).toBeOnTheScreen();
  });

  it('gives a trail run its duration and elevation tiles and no gym words (B50, B52)', async () => {
    withSession({
      type: 'trail',
      duration_minutes: null,
      exercises: [
        {
          session_exercise_id: 'se9',
          exercise: { id: 'e9', name: 'Tirada de montaña', muscle_group: null, equipment: null, type: 'cardio', image_url: null },
          sets: null,
          reps: null,
          rpe: null,
          rest_seconds: null,
          prescription: [
            { key: 'duration_minutes', label: 'Duración (min)', value: '105' },
            { key: 'elevation_gain_m', label: 'Desnivel (m)', value: '400' },
          ],
        },
      ],
    });
    render(<TrainingDetail />);

    expect(await screen.findByText('Partes del entreno')).toBeOnTheScreen();
    expect(screen.getByLabelText('Duración: 105 min')).toBeOnTheScreen();
    expect(screen.getByLabelText('Desnivel: 400 m')).toBeOnTheScreen();
    expect(screen.getByText('400 m de desnivel')).toBeOnTheScreen();
    expect(screen.queryByText('Ejercicios')).toBeNull();
    expect(screen.queryByText(/ejercicio hecho/)).toBeNull();
    expect(screen.queryByText('¿Te molesta algo? Toca Cambiar.')).toBeNull();
    expect(screen.getByText('¿No puedes hacer alguna parte? Toca Cambiar.')).toBeOnTheScreen();
  });

  it('reads a padel drill as rounds of time with the rest in the same line (B51)', async () => {
    withSession({
      type: 'padel',
      duration_minutes: null,
      exercises: [
        {
          session_exercise_id: 'se7',
          exercise: { id: 'e7', name: 'Bandeja', muscle_group: null, equipment: null, type: 'skill', image_url: null },
          sets: 2,
          reps: null,
          rpe: null,
          rest_seconds: 60,
          prescription: [
            { key: 'sets', label: 'Series', value: '2' },
            { key: 'duration_minutes', label: 'Duración (min)', value: '5' },
            { key: 'rpe', label: 'RPE', value: '4' },
          ],
        },
      ],
    });
    render(<TrainingDetail />);

    expect(await screen.findByText('2 × 5 min')).toBeOnTheScreen();
    expect(screen.getByText('Descanso 60 s · Esfuerzo 4/10')).toBeOnTheScreen();
    expect(screen.getByLabelText('Duración: 10 min')).toBeOnTheScreen();
    expect(screen.queryByText(/Series:/)).toBeNull();
  });
});

describe('Training detail motion and labels (NUTRI-113)', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockParams = { id: 't1', sessionId: 's1' };
    mockGetTrainingPlan.mockResolvedValue(plan);
    mockListExercises.mockResolvedValue([
      { id: 'e1', name: 'Sentadilla', equipment: 'gym', image_url: null },
      { id: 'e3', name: 'Prensa', equipment: 'gym', image_url: null },
    ]);
    mockSubstitute.mockResolvedValue({ substitution_id: 'x' });
  });
  afterEach(() => jest.restoreAllMocks());

  it('names each «Cambiar» after its exercise (B24)', async () => {
    render(<TrainingDetail />);

    expect(await screen.findByRole('button', { name: 'Cambiar Sentadilla' })).toBeOnTheScreen();
    expect(screen.getByRole('button', { name: 'Cambiar Remo' })).toBeOnTheScreen();
  });

  it('says the change is done after confirming it here (B37)', async () => {
    render(<TrainingDetail />);

    fireEvent.press(await screen.findByRole('button', { name: 'Cambiar Sentadilla' }));
    fireEvent.press(await screen.findByText('Prensa'));
    fireEvent.press(screen.getByText('Confirmar cambio'));

    expect(await screen.findByText('Ejercicio cambiado. Ya lo tienes en tu entreno.')).toBeOnTheScreen();
  });

  it('says the change is done when coming back from the exercise detail (B37)', async () => {
    announceChange('exercise');
    render(<TrainingDetail />);

    expect(await screen.findByText('Ejercicio cambiado. Ya lo tienes en tu entreno.')).toBeOnTheScreen();
  });

  it('fades the «Entreno completado» status in, and not under Reduce Motion (B30)', async () => {
    mockGetTrainingPlan.mockResolvedValue({ ...plan, sessions: [{ ...session, completed: true, completed_at: AT }] });
    const { unmount } = render(<TrainingDetail />);
    const reveal = () => {
      let node = screen.getByText('Entreno completado').parent;
      while (node && !('entering' in node.props)) node = node.parent;
      return node;
    };

    await screen.findByText('Entreno completado');
    expect(reveal()?.props.entering).toBeDefined();
    unmount();

    jest.spyOn(Reanimated, 'useReducedMotion').mockReturnValue(true);
    render(<TrainingDetail />);
    await screen.findByText('Entreno completado');
    expect(reveal()?.props.entering).toBeUndefined();
  });

  it('draws the read-only check of a closed session with the `control` ring', async () => {
    mockGetTrainingPlan.mockResolvedValue({
      ...plan,
      sessions: [{ ...session, skipped: true, feedback: { rpe: null, comment: 'Lluvia' } }],
    });
    render(<TrainingDetail />);

    const mark = await screen.findByRole('checkbox', { name: 'Sentadilla' });
    const circle = screen.UNSAFE_getAllByType(View).find((node) => node.parent === mark);
    expect(StyleSheet.flatten(circle?.props.style)).toMatchObject({ borderColor: Colors.light.control });
  });
});
