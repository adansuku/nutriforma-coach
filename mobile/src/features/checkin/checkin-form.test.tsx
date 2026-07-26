import React from 'react';
import { fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import Checkin from '@/app/(app)/checkin';
import * as checkinsApi from '@/api/checkins';

jest.mock('@/api/checkins');
jest.mock('@/api/injuries', () => ({ createInjury: jest.fn() }));

const mockPrepare = checkinsApi.prepareCheckin as jest.Mock;
const mockListCheckins = checkinsApi.listCheckins as jest.Mock;
const mockListAdjustments = checkinsApi.listAdjustments as jest.Mock;
const mockCreateCheckin = checkinsApi.createCheckin as jest.Mock;

const preparePayload = { week: 3, weight: 78, workouts_done: null, workouts_planned: 4 };

describe('Checkin screen', () => {
  beforeEach(() => {
    jest.clearAllMocks();
  });

  it('shows the form when there is no check-in for the current week yet', async () => {
    mockPrepare.mockResolvedValue(preparePayload);
    mockListCheckins.mockResolvedValue([]);
    mockListAdjustments.mockResolvedValue([]);

    render(<Checkin />);

    await waitFor(() => expect(screen.getByText('Enviar check-in')).toBeTruthy(), { timeout: 3000 });
    expect(screen.getByText(/4 entrenos planificados/)).toBeTruthy();
  });

  it('shows a summary instead of the form when this week is already checked in', async () => {
    const existing = { id: 'ck1', week: 3 };
    const adjustment = {
      id: 'a1',
      checkin_id: 'ck1',
      rule: 'R1',
      delta_kcal: -8,
      delta_volume: 0,
      notes: 'Bajamos un poco las calorías.',
      date: null,
    };
    mockPrepare.mockResolvedValue(preparePayload);
    mockListCheckins.mockResolvedValue([existing]);
    mockListAdjustments.mockResolvedValue([adjustment]);

    render(<Checkin />);

    await waitFor(() => expect(screen.getByText('Ajustamos tu plan')).toBeTruthy());
    expect(screen.getByText('Bajamos un poco las calorías.')).toBeTruthy();
    expect(screen.getByText('-8%')).toBeTruthy();
    expect(screen.queryByText('Enviar check-in')).toBeNull();
  });

  it('shows a neutral message when the existing check-in has no adjustment', async () => {
    mockPrepare.mockResolvedValue(preparePayload);
    mockListCheckins.mockResolvedValue([{ id: 'ck1', week: 3 }]);
    mockListAdjustments.mockResolvedValue([]);

    render(<Checkin />);

    await waitFor(() => expect(screen.getByText('Sin ajustes esta semana')).toBeTruthy());
  });

  it('submitting the form with an adjustment shows the result', async () => {
    mockPrepare.mockResolvedValue(preparePayload);
    mockListCheckins.mockResolvedValue([]);
    mockListAdjustments.mockResolvedValue([]);
    mockCreateCheckin.mockResolvedValue({
      checkin: { id: 'ck2', week: 3 },
      adjustment: { id: 'a2', checkin_id: 'ck2', rule: 'R7', delta_kcal: 0, delta_volume: -0.25, notes: 'Bajamos volumen.', date: null },
    });

    render(<Checkin />);
    await waitFor(() => expect(screen.getByText('Enviar check-in')).toBeTruthy());

    fireEvent.press(screen.getByText('Enviar check-in'));

    await waitFor(() => expect(screen.getByText('Ajustamos tu plan')).toBeTruthy());
    expect(screen.getByText('Bajamos volumen.')).toBeTruthy();
    expect(screen.getByText('-25%')).toBeTruthy();
  });

  it('submitting the form with no applicable rule shows the neutral message', async () => {
    mockPrepare.mockResolvedValue(preparePayload);
    mockListCheckins.mockResolvedValue([]);
    mockListAdjustments.mockResolvedValue([]);
    mockCreateCheckin.mockResolvedValue({ checkin: { id: 'ck3', week: 3 }, adjustment: null });

    render(<Checkin />);
    await waitFor(() => expect(screen.getByText('Enviar check-in')).toBeTruthy());

    fireEvent.press(screen.getByText('Enviar check-in'));

    await waitFor(() => expect(screen.getByText('Sin ajustes esta semana')).toBeTruthy());
  });

  it('shows the clinical disclaimer in the summary when bloating is high, even under a non-R10 governing rule', async () => {
    // Regression: the summary previously only checked `rule === 'R10'` and read
    // digestive signals from the (empty) live form instead of the historical
    // checkin — so a bloating>=2 week governed by e.g. R1 never showed it.
    const existing = { id: 'ck1', week: 3, digest_bloating: 3, digest_transit: 4 };
    const adjustment = {
      id: 'a1', checkin_id: 'ck1', rule: 'R1', delta_kcal: -8, delta_volume: 0,
      notes: 'Bajamos un poco las calorías.', date: null,
    };
    mockPrepare.mockResolvedValue(preparePayload);
    mockListCheckins.mockResolvedValue([existing]);
    mockListAdjustments.mockResolvedValue([adjustment]);

    render(<Checkin />);

    await waitFor(() => expect(screen.getByText('Ajustamos tu plan')).toBeTruthy());
    expect(screen.getByText(/herramienta de bienestar y educación nutricional/)).toBeTruthy();
  });

  it('does not show the clinical disclaimer in the summary when digestive signals are normal', async () => {
    const existing = { id: 'ck1', week: 3, digest_bloating: 0, digest_transit: 4 };
    const adjustment = {
      id: 'a1', checkin_id: 'ck1', rule: 'R1', delta_kcal: -8, delta_volume: 0,
      notes: 'Bajamos un poco las calorías.', date: null,
    };
    mockPrepare.mockResolvedValue(preparePayload);
    mockListCheckins.mockResolvedValue([existing]);
    mockListAdjustments.mockResolvedValue([adjustment]);

    render(<Checkin />);

    await waitFor(() => expect(screen.getByText('Ajustamos tu plan')).toBeTruthy());
    expect(screen.queryByText(/herramienta de bienestar y educación nutricional/)).toBeNull();
  });
});
