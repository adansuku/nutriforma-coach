import React from 'react';
import { StyleSheet, Text } from 'react-native';
import * as Reanimated from 'react-native-reanimated';
import type { ReactTestInstance } from 'react-test-renderer';
import { act, fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import Checkin from '@/app/(app)/checkin';
import * as checkinsApi from '@/api/checkins';
import { ApiError } from '@/api/client';
import * as plansApi from '@/api/plans';

jest.mock('@/api/checkins');
jest.mock('@/api/plans');

// Capture the focus callback to replay "coming back to the tab".
let mockFocus: (() => void) | undefined;
const mockPush = jest.fn();
jest.mock('expo-router', () => ({
  ...jest.requireActual('expo-router'),
  useRouter: () => ({ push: mockPush, back: jest.fn(), replace: jest.fn(), canGoBack: () => false }),
  useFocusEffect: (effect: () => void) => {
    mockFocus = effect;
  },
}));

const mockPrepare = checkinsApi.prepareCheckin as jest.Mock;
const mockListCheckins = checkinsApi.listCheckins as jest.Mock;
const mockListAdjustments = checkinsApi.listAdjustments as jest.Mock;
const mockCreateCheckin = checkinsApi.createCheckin as jest.Mock;
const mockLatestNutrition = plansApi.latestNutritionPlan as jest.Mock;

/** `entering` of the nearest animated wrapper of `element` (undefined if it does not animate). */
function enteringOf(element: ReactTestInstance) {
  let node: ReactTestInstance | null = element;
  while (node && !('entering' in node.props)) node = node.parent;
  return node?.props.entering;
}

const preparePayload = { week: 3, weight: 78, workouts_done: null, workouts_planned: 4 };

async function next() {
  fireEvent.press(screen.getByText('Siguiente'));
}

async function reachDigestStep() {
  await screen.findByText('¿Cuánto pesas?');
  await next(); // weight
  fireEvent.press(screen.getByText('Casi todo'));
  await next(); // adherence
  fireEvent.press(screen.getByText('3'));
  await next(); // workouts
  fireEvent.press(screen.getByText('Normal'));
  await next(); // energy
  fireEvent.press(screen.getByText('Poca'));
  await next(); // hunger
  fireEvent.press(screen.getByText('Bien'));
  await next(); // sleep -> digest
  await screen.findByText('¿Cómo ha ido tu digestión?');
}

describe('Checkin screen', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockPrepare.mockResolvedValue(preparePayload);
    mockListCheckins.mockResolvedValue([]);
    mockListAdjustments.mockResolvedValue([]);
    mockLatestNutrition.mockResolvedValue(null);
  });

  describe('states (NUTRI-112)', () => {
    it('shows the header and a skeleton while loading, not a bare spinner (C1, C11)', () => {
      mockPrepare.mockReturnValue(new Promise(() => {}));

      render(<Checkin />);

      expect(screen.getByRole('header', { name: 'Check-in' })).toBeTruthy();
      expect(screen.getAllByLabelText('Cargando…').length).toBeGreaterThan(0);
      expect(screen.queryByText('¿Cuánto pesas?')).toBeNull();
    });

    it('shows an error with Reintentar when the load fails and recovers on retry (C1)', async () => {
      mockPrepare.mockRejectedValueOnce(new ApiError(500, 'boom'));

      render(<Checkin />);

      expect(await screen.findByText('No hemos podido cargar esto')).toBeTruthy();
      expect(screen.getByRole('header', { name: 'Check-in' })).toBeTruthy();
      expect(screen.queryByText('¿Cuánto pesas?')).toBeNull();

      fireEvent.press(screen.getByText('Reintentar'));

      expect(await screen.findByText('¿Cuánto pesas?')).toBeTruthy();
      expect(mockPrepare).toHaveBeenCalledTimes(2);
    });

    it('says to check the connection when offline (C1)', async () => {
      mockListCheckins.mockRejectedValue(new ApiError(0, 'offline', 'offline'));

      render(<Checkin />);

      expect(await screen.findByText('Sin conexión')).toBeTruthy();
      expect(screen.getByText('Reintentar')).toBeTruthy();
    });

    it('still opens the form when only the nutrition plan fails', async () => {
      mockLatestNutrition.mockRejectedValue(new ApiError(500, 'boom'));

      render(<Checkin />);

      expect(await screen.findByText('¿Cuánto pesas?')).toBeTruthy();
    });

    it('says what failed when sending, keeping the answers (C10)', async () => {
      mockCreateCheckin.mockRejectedValue(new ApiError(0, 'Comprueba tu conexión a internet.', 'offline'));

      render(<Checkin />);
      await reachDigestStep();
      fireEvent.press(screen.getByText('Saltar este paso'));

      expect(await screen.findByText('No hemos podido enviar tu check-in')).toBeTruthy();
      expect(screen.getByText('Comprueba tu conexión a internet.')).toBeTruthy();
      expect(screen.queryByText(/Revisa los datos/)).toBeNull();
      // Still on the last step, ready to send again.
      expect(screen.getByText('¿Cómo ha ido tu digestión?')).toBeTruthy();
    });

    it('moves the weight with the −/+ buttons in steps of 0,1 kg (C4)', async () => {
      render(<Checkin />);

      const field = await screen.findByLabelText('Peso, kg');
      expect(field.props.value).toBe('78');
      fireEvent.press(screen.getByRole('button', { name: 'Sumar 0,1 kg' }));
      expect(field.props.value).toBe('78,1');
      fireEvent.press(screen.getByRole('button', { name: 'Restar 0,1 kg' }));
      fireEvent.press(screen.getByRole('button', { name: 'Restar 0,1 kg' }));
      expect(field.props.value).toBe('77,9');
    });

    it('keeps the field while typing «81,5» and sends 81.5 (C2)', async () => {
      mockCreateCheckin.mockResolvedValue({ checkin: { id: 'ck2', week: 3 }, adjustment: null });
      render(<Checkin />);

      const field = await screen.findByLabelText('Peso, kg');
      fireEvent.changeText(field, '8');
      // Out of range on the way: the same field stays, with the reason.
      expect(screen.getByText('Escribe un peso entre 30 y 300 kg.')).toBeTruthy();
      fireEvent.changeText(field, '81');
      expect(screen.getByLabelText('Peso, kg')).toBe(field);
      fireEvent.changeText(field, '81,');
      fireEvent.changeText(field, '81,5');
      expect(screen.getByLabelText('Peso, kg').props.value).toBe('81,5');
      expect(screen.queryByText('Escribe un peso entre 30 y 300 kg.')).toBeNull();

      await next();
      fireEvent.press(await screen.findByText('Casi todo'));
      await next();
      fireEvent.press(screen.getByText('3'));
      await next();
      fireEvent.press(screen.getByText('Normal'));
      await next();
      fireEvent.press(screen.getByText('Poca'));
      await next();
      fireEvent.press(screen.getByText('Bien'));
      await next();
      fireEvent.press(await screen.findByText('Saltar este paso'));

      await waitFor(() => expect(mockCreateCheckin).toHaveBeenCalledWith(expect.objectContaining({ weight: 81.5 })));
    });
  });

  describe('motion and accessibility (NUTRI-113)', () => {
    afterEach(() => jest.restoreAllMocks());

    it('reads each question as a header and slides each new step in (C5, T3)', async () => {
      render(<Checkin />);

      expect(await screen.findByRole('header', { name: '¿Cuánto pesas?' })).toBeTruthy();
      expect(enteringOf(screen.getByText('¿Cuánto pesas?'))).toBeDefined();
      await next();
      expect(await screen.findByRole('header', { name: '¿Has seguido el plan de comidas?' })).toBeTruthy();
      expect(enteringOf(screen.getByText('¿Has seguido el plan de comidas?'))).toBeDefined();
    });

    it('moves nothing under Reduce Motion, steps or result', async () => {
      jest.spyOn(Reanimated, 'useReducedMotion').mockReturnValue(true);
      mockCreateCheckin.mockResolvedValue({ checkin: { id: 'ck2', week: 3 }, adjustment: null });
      render(<Checkin />);

      await screen.findByText('¿Cuánto pesas?');
      expect(enteringOf(screen.getByText('¿Cuánto pesas?'))).toBeUndefined();
      await reachDigestStep();
      fireEvent.press(screen.getByText('Saltar este paso'));
      const title = await screen.findByText('Todo en orden, seguimos igual');
      expect(enteringOf(title)).toBeUndefined();
    });

    it('lets the «sin cambios» result rise in when motion is allowed (C5)', async () => {
      mockCreateCheckin.mockResolvedValue({ checkin: { id: 'ck2', week: 3 }, adjustment: null });
      render(<Checkin />);
      await reachDigestStep();
      fireEvent.press(screen.getByText('Saltar este paso'));

      const title = await screen.findByText('Todo en orden, seguimos igual');
      expect(screen.getByRole('header', { name: 'Todo en orden, seguimos igual' })).toBeTruthy();
      expect(enteringOf(title)).toBeDefined();
    });

    it('spaces the workout chips 8 px apart (C3)', async () => {
      render(<Checkin />);
      await screen.findByText('¿Cuánto pesas?');
      await next();
      fireEvent.press(await screen.findByText('Casi todo'));
      await next();

      const chip = await screen.findByRole('button', { name: '3' });
      let row = chip.parent;
      while (row && StyleSheet.flatten(row.props.style)?.flexWrap !== 'wrap') row = row.parent;
      expect(StyleSheet.flatten(row!.props.style).gap).toBeGreaterThanOrEqual(8);
    });
  });

  it('walks one question per screen and submits without the optional step', async () => {
    mockCreateCheckin.mockResolvedValue({ checkin: { id: 'ck2', week: 3 }, adjustment: null });

    render(<Checkin />);

    await screen.findByText('¿Cuánto pesas?');
    expect(screen.getByText('Pregunta 1 de 6')).toBeTruthy();
    expect(screen.getByText('La semana pasada: 78 kg')).toBeTruthy();
    await next();

    expect(await screen.findByText('¿Has seguido el plan de comidas?')).toBeTruthy();
    expect(screen.getByText('Pregunta 2 de 6')).toBeTruthy();
    // «Siguiente» is blocked until the question is answered.
    await next();
    expect(screen.getByText('¿Has seguido el plan de comidas?')).toBeTruthy();
    fireEvent.press(screen.getByText('Casi todo'));
    await next();

    expect(await screen.findByText('¿Cuántos entrenos has completado?')).toBeTruthy();
    expect(screen.getByText('Esta semana tenías 4 entrenos planificados.')).toBeTruthy();
    fireEvent.press(screen.getByText('3'));
    await next();

    expect(await screen.findByText('¿Cómo ha sido tu energía?')).toBeTruthy();
    fireEvent.press(screen.getByText('Normal'));
    await next();

    expect(await screen.findByText('¿Has pasado hambre?')).toBeTruthy();
    fireEvent.press(screen.getByText('Poca'));
    await next();

    expect(await screen.findByText('¿Cómo has dormido?')).toBeTruthy();
    fireEvent.press(screen.getByText('Bien'));
    await next();

    await screen.findByText('¿Cómo ha ido tu digestión?');
    fireEvent.press(screen.getByText('Saltar este paso'));

    await waitFor(() =>
      expect(mockCreateCheckin).toHaveBeenCalledWith({
        week: 3,
        weight: 78,
        adherence: 4,
        workouts_done: 3,
        energy: 3,
        hunger: 2,
        sleep: 4,
      }),
    );
    expect(await screen.findByText('Todo en orden, seguimos igual')).toBeTruthy();
  });

  it('pre-fills the workouts marked as done in the app (NUTRI-024)', async () => {
    mockPrepare.mockResolvedValue({ ...preparePayload, workouts_done: 2 });

    render(<Checkin />);

    await screen.findByText('¿Cuánto pesas?');
    await next();
    fireEvent.press(await screen.findByText('Casi todo'));
    await next();

    expect(await screen.findByText('¿Cuántos entrenos has completado?')).toBeTruthy();
    expect(screen.getByText('Has marcado 2 en la app. Corrígelo si no cuadra.')).toBeTruthy();
    expect(screen.getByRole('button', { name: '2' })).toBeSelected();

    // Already answered: «Siguiente» moves on without touching the chips.
    await next();
    expect(await screen.findByText('¿Cómo ha sido tu energía?')).toBeTruthy();
  });

  it('offers the pre-filled count even above the usual range', async () => {
    mockPrepare.mockResolvedValue({ ...preparePayload, workouts_planned: 2, workouts_done: 9 });

    render(<Checkin />);

    await screen.findByText('¿Cuánto pesas?');
    await next();
    fireEvent.press(await screen.findByText('Casi todo'));
    await next();

    expect(await screen.findByRole('button', { name: '9' })).toBeSelected();
  });

  it('asks without a pre-filled answer when prepare sends null', async () => {
    render(<Checkin />);

    await screen.findByText('¿Cuánto pesas?');
    await next();
    fireEvent.press(await screen.findByText('Casi todo'));
    await next();

    expect(await screen.findByText('¿Cuántos entrenos has completado?')).toBeTruthy();
    expect(screen.queryByText(/Has marcado/)).toBeNull();
    await next();
    expect(screen.getByText('¿Cuántos entrenos has completado?')).toBeTruthy();
  });

  it('keeps the answers when going back', async () => {
    render(<Checkin />);

    await screen.findByText('¿Cuánto pesas?');
    await next();
    fireEvent.press(await screen.findByText('Casi todo'));
    await next();

    expect(await screen.findByText('¿Cuántos entrenos has completado?')).toBeTruthy();
    fireEvent.press(screen.getByText('Atrás'));

    // Back on adherence with the answer intact: «Siguiente» is enabled again.
    await screen.findByText('¿Has seguido el plan de comidas?');
    await next();
    expect(await screen.findByText('¿Cuántos entrenos has completado?')).toBeTruthy();
  });

  it('sends the optional digestive block only when answered', async () => {
    mockCreateCheckin.mockResolvedValue({ checkin: { id: 'ck2', week: 3 }, adjustment: null });

    render(<Checkin />);
    await reachDigestStep();

    // Nothing chosen: neither button sends.
    fireEvent.press(screen.getByText('Enviar check-in'));
    expect(mockCreateCheckin).not.toHaveBeenCalled();

    fireEvent.press(screen.getByText('Moderada'));
    fireEvent.press(screen.getByText('4 — Normal'));
    fireEvent.press(screen.getByText('Enviar check-in'));

    await waitFor(() =>
      expect(mockCreateCheckin).toHaveBeenCalledWith(
        expect.objectContaining({ digest_bloating: 2, digest_transit: 4 }),
      ),
    );
  });

  it('asks for the weight with the keyboard when there is no last measurement', async () => {
    mockPrepare.mockResolvedValue({ ...preparePayload, weight: null });

    render(<Checkin />);

    const field = await screen.findByLabelText('Peso, kg');
    fireEvent.changeText(field, '7');
    // Out of range keeps the field (and the reason) on screen.
    expect(screen.getByText('Escribe un peso entre 30 y 300 kg.')).toBeTruthy();
    fireEvent.changeText(field, '78');
    await next();
    expect(await screen.findByText('¿Has seguido el plan de comidas?')).toBeTruthy();
  });

  it('does not send the digestive answers when the step is skipped', async () => {
    mockCreateCheckin.mockResolvedValue({ checkin: { id: 'ck2', week: 3 }, adjustment: null });

    render(<Checkin />);
    await reachDigestStep();

    fireEvent.press(screen.getByText('Intensa'));
    fireEvent.press(screen.getByText('Saltar este paso'));

    await waitFor(() => expect(mockCreateCheckin).toHaveBeenCalled());
    const payload = mockCreateCheckin.mock.calls[0][0];
    expect(payload.digest_bloating).toBeUndefined();
    expect(payload.digest_transit).toBeUndefined();
    expect(await screen.findByText('Todo en orden, seguimos igual')).toBeTruthy();
    // A skipped step must not trigger the clinical result disclaimer.
    expect(screen.queryByText(/herramienta de bienestar y educación nutricional/)).toBeNull();
  });

  it('shows the clinical disclaimer on the digestive step when a signal is out of range', async () => {
    render(<Checkin />);
    await reachDigestStep();

    fireEvent.press(screen.getByText('Intensa'));

    expect(screen.getByText(/herramienta de bienestar y educación nutricional/)).toBeTruthy();
  });

  it('shows the result with before → after kcal and the volume delta', async () => {
    mockLatestNutrition.mockResolvedValue({ target_kcal: 2340 });
    mockCreateCheckin.mockResolvedValue({
      checkin: { id: 'ck2', week: 3 },
      adjustment: {
        id: 'a2',
        checkin_id: 'ck2',
        rule: 'R1',
        delta_kcal: -8,
        delta_volume: -0.25,
        notes: 'Bajamos un poco las calorías.',
        date: null,
      },
    });

    render(<Checkin />);
    await reachDigestStep();
    fireEvent.press(screen.getByText('Saltar este paso'));

    expect(await screen.findByText('Tu próxima semana')).toBeTruthy();
    expect(screen.getByText('Bajamos un poco las calorías.')).toBeTruthy();
    expect(screen.getByText('2 340 → 2 153 kcal')).toBeTruthy();
    expect(screen.getByText('-25%')).toBeTruthy();

    // The result is not a dead end (C6).
    fireEvent.press(screen.getByRole('button', { name: 'Volver a Hoy' }));
    expect(mockPush).toHaveBeenCalledWith('/(app)/plan');
  });

  it('is a root tab: no back arrow on the form or on the result (C7)', async () => {
    mockCreateCheckin.mockResolvedValue({ checkin: { id: 'ck2', week: 3 }, adjustment: null });

    render(<Checkin />);
    await reachDigestStep();
    // Only the in-flow «Atrás» between steps.
    expect(screen.getAllByRole('button', { name: 'Atrás' })).toHaveLength(1);
    expect(screen.getByRole('header', { name: 'Check-in' })).toBeTruthy();

    fireEvent.press(screen.getByText('Saltar este paso'));
    expect(await screen.findByText('Todo en orden, seguimos igual')).toBeTruthy();
    expect(screen.queryByRole('button', { name: 'Atrás' })).toBeNull();
    expect(screen.getByRole('button', { name: 'Volver a Hoy' })).toBeTruthy();
  });

  it('shows the summary instead of the form when this week is already checked in', async () => {
    mockListCheckins.mockResolvedValue([{ id: 'ck1', week: 3 }]);
    mockListAdjustments.mockResolvedValue([
      {
        id: 'a1',
        checkin_id: 'ck1',
        rule: 'R1',
        delta_kcal: -8,
        delta_volume: 0,
        notes: 'Bajamos un poco las calorías.',
        date: null,
      },
    ]);

    render(<Checkin />);

    await waitFor(() => expect(screen.getByText('Bajamos un poco las calorías.')).toBeTruthy());
    expect(screen.queryByText('¿Cuánto pesas?')).toBeNull();
    expect(screen.queryByText('Enviar check-in')).toBeNull();
  });

  it('shows a neutral message when the existing check-in has no adjustment', async () => {
    mockListCheckins.mockResolvedValue([{ id: 'ck1', week: 3 }]);

    render(<Checkin />);

    await waitFor(() => expect(screen.getByText('Todo en orden, seguimos igual')).toBeTruthy());
  });

  it('shows the clinical disclaimer in the summary when bloating is high, even under a non-R10 rule', async () => {
    mockListCheckins.mockResolvedValue([{ id: 'ck1', week: 3, digest_bloating: 3, digest_transit: 4 }]);
    mockListAdjustments.mockResolvedValue([
      {
        id: 'a1',
        checkin_id: 'ck1',
        rule: 'R1',
        delta_kcal: -8,
        delta_volume: 0,
        notes: 'Bajamos un poco las calorías.',
        date: null,
      },
    ]);

    render(<Checkin />);

    await waitFor(() => expect(screen.getByText('Bajamos un poco las calorías.')).toBeTruthy());
    expect(screen.getByText(/herramienta de bienestar y educación nutricional/)).toBeTruthy();
  });

  it('does not show the clinical disclaimer in the summary when digestive signals are normal', async () => {
    mockListCheckins.mockResolvedValue([{ id: 'ck1', week: 3, digest_bloating: 0, digest_transit: 4 }]);
    mockListAdjustments.mockResolvedValue([
      {
        id: 'a1',
        checkin_id: 'ck1',
        rule: 'R1',
        delta_kcal: -8,
        delta_volume: 0,
        notes: 'Bajamos un poco las calorías.',
        date: null,
      },
    ]);

    render(<Checkin />);

    await waitFor(() => expect(screen.getByText('Bajamos un poco las calorías.')).toBeTruthy());
    expect(screen.queryByText(/herramienta de bienestar y educación nutricional/)).toBeNull();
  });

  const review = {
    status: 'proposed',
    comment: null,
    delta_kcal: null,
    delta_volume: null,
    notes: null,
    decided_at: null,
  };

  it('tells a coached athlete the coach will review it, with no proposal', async () => {
    mockCreateCheckin.mockResolvedValue({ checkin: { id: 'ck2', week: 3 }, adjustment: null, review });

    render(<Checkin />);
    await reachDigestStep();
    fireEvent.press(screen.getByText('Saltar este paso'));

    expect(await screen.findByText('Tu entrenador lo revisará')).toBeTruthy();
    expect(screen.queryByText('Todo en orden, seguimos igual')).toBeNull();
    expect(screen.queryByText('Tu próxima semana')).toBeNull();
    expect(screen.queryByText(/Calorías:|Volumen de entreno:/)).toBeNull();
  });

  it.each([
    ['applied', 'Revisado por tu entrenador'],
    ['modified', 'Tu entrenador ha ajustado tu plan'],
  ])('shows the %s change in plain words with the comment and note', async (status, title) => {
    mockListCheckins.mockResolvedValue([
      {
        id: 'ck1',
        week: 3,
        review: {
          ...review,
          status,
          delta_kcal: -8,
          delta_volume: 0.1,
          notes: 'Nota del motor.',
          comment: 'Buen trabajo.',
        },
      },
    ]);

    render(<Checkin />);

    expect(await screen.findByText(title)).toBeTruthy();
    expect(screen.getByText('Calorías: un 8 % menos')).toBeTruthy();
    expect(screen.getByText('Volumen de entreno: un 10 % más')).toBeTruthy();
    expect(screen.getByText('Nota del motor.')).toBeTruthy();
    expect(screen.getByText('Buen trabajo.')).toBeTruthy();
  });

  it.each([
    ['discarded', 'Tu plan sigue igual'],
    ['superseded', 'Sustituido por un check-in más reciente'],
    ['applied', 'Sin cambios en tus calorías ni en tu entreno.'],
  ])('shows the %s review without a change', async (status, text) => {
    mockListCheckins.mockResolvedValue([{ id: 'ck1', week: 3, review: { ...review, status } }]);

    render(<Checkin />);

    expect(await screen.findByText(text)).toBeTruthy();
    expect(screen.queryByText(/Calorías:/)).toBeNull();
  });

  it('shows the previous review below question 1 and its buttons (C8)', async () => {
    mockListCheckins.mockResolvedValue([
      { id: 'ck1', week: 2, review: { ...review, status: 'discarded', comment: 'Seguimos.' } },
    ]);

    render(<Checkin />);

    expect(await screen.findByText('Tu check-in de la semana 2')).toBeTruthy();
    expect(screen.getByText('Seguimos.')).toBeTruthy();
    const texts = screen.UNSAFE_getAllByType(Text).map((node) => String(node.props.children));
    const at = (text: string) => texts.indexOf(text);
    expect(at('¿Cuánto pesas?')).toBeLessThan(at('Siguiente'));
    expect(at('Siguiente')).toBeLessThan(at('Tu check-in de la semana 2'));

    // Only on question 1.
    await next();
    expect(await screen.findByText('¿Has seguido el plan de comidas?')).toBeTruthy();
    expect(screen.queryByText('Tu check-in de la semana 2')).toBeNull();
  });

  it('picks up the coach decision when the tab is focused again', async () => {
    mockListCheckins.mockResolvedValue([{ id: 'ck1', week: 3, review }]);

    render(<Checkin />);
    expect(await screen.findByText('Tu entrenador lo revisará')).toBeTruthy();

    mockListCheckins.mockResolvedValue([{ id: 'ck1', week: 3, review: { ...review, status: 'discarded' } }]);
    await act(async () => mockFocus?.());

    expect(screen.getByText('Tu plan sigue igual')).toBeTruthy();
  });

  it('drops the pending message after leaving the coach', async () => {
    mockCreateCheckin.mockResolvedValue({ checkin: { id: 'ck2', week: 3 }, adjustment: null, review });

    render(<Checkin />);
    await reachDigestStep();
    fireEvent.press(screen.getByText('Saltar este paso'));
    expect(await screen.findByText('Tu entrenador lo revisará')).toBeTruthy();

    // Unlinked: the API now returns the same check-in with no review.
    mockListCheckins.mockResolvedValue([{ id: 'ck2', week: 3, review: null }]);
    await act(async () => mockFocus?.());

    expect(screen.queryByText('Tu entrenador lo revisará')).toBeNull();
  });
});
