import React from 'react';
import { fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import Progress from '@/app/(app)/progress';
import * as goalsApi from '@/api/goals';
import * as measurementsApi from '@/api/measurements';

jest.mock('@/api/measurements');
jest.mock('@/api/goals');

const mockListMeasurements = measurementsApi.listMeasurements as jest.Mock;
const mockGetProgress = measurementsApi.getProgress as jest.Mock;
const mockCreateMeasurement = measurementsApi.createMeasurement as jest.Mock;
const mockListGoals = goalsApi.listGoals as jest.Mock;

const emptySeries = { weight: [], adherence: [], performance: [], energy: [] };

const weightSeries = {
  ...emptySeries,
  weight: [
    { date: '2026-10-01', value: 79.6 },
    { date: '2026-10-25', value: 78.4 },
  ],
};

// Dates derived from today so the suite does not rot with the calendar.
function inDays(days: number): string {
  const date = new Date();
  date.setDate(date.getDate() + days);

  return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}-${String(date.getDate()).padStart(2, '0')}`;
}

const goal = {
  id: 'g1',
  profile_id: 'p1',
  event_type: 'half_marathon',
  target_date: inDays(42),
  target_metric: null,
  starting_level: null,
  priority: 1,
  status: 'active',
  viability: {
    status: 'viable',
    message: 'Tienes margen suficiente para prepararla.',
    min_weeks_required: 12,
    weeks_available: 6,
  },
};

describe('Progress screen', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockListMeasurements.mockResolvedValue([]);
    mockGetProgress.mockResolvedValue(emptySeries);
    mockListGoals.mockResolvedValue([]);
    mockCreateMeasurement.mockResolvedValue({ id: 'm1' });
  });

  it('shows the empty state and still offers to register a measurement', async () => {
    render(<Progress />);

    expect(await screen.findByText('Aún no tienes medidas')).toBeOnTheScreen();
    expect(screen.getByText('Registrar medida')).toBeOnTheScreen();
    expect(screen.getByText('Aún no tienes un objetivo con fecha')).toBeOnTheScreen();
  });

  it('shows the current weight, the weekly delta and the goal countdown', async () => {
    mockListMeasurements.mockResolvedValue([{ id: 'm1', date: '2026-10-25', weight: 78.4, body_fat_pct: null, measurements: null, photo_url: null }]);
    mockGetProgress.mockResolvedValue(weightSeries);
    mockListGoals.mockResolvedValue([goal]);

    render(<Progress />);

    expect(await screen.findByText(/78,4/)).toBeOnTheScreen();
    expect(screen.getByText('-1,2 kg desde la última medida')).toBeOnTheScreen();
    expect(screen.getByText('Última medida: domingo 25 de octubre')).toBeOnTheScreen();
    expect(screen.getByText('Media maratón')).toBeOnTheScreen();
    expect(screen.getByText('Quedan 6 semanas')).toBeOnTheScreen();
    expect(screen.getByText('Tienes margen suficiente para prepararla.')).toBeOnTheScreen();
    // The chart exposes its data as text for screen readers.
    expect(screen.getByLabelText(/^Peso: 2 medidas/)).toBeOnTheScreen();
  });

  it('ignores a past goal and uses the singular countdown in the last week', async () => {
    mockGetProgress.mockResolvedValue(weightSeries);
    mockListGoals.mockResolvedValue([
      { ...goal, id: 'past', target_date: inDays(-10) },
      { ...goal, id: 'soon', event_type: '10k', target_date: inDays(7), viability: { ...goal.viability, weeks_available: 1 } },
    ]);

    render(<Progress />);

    expect(await screen.findByText('10 km')).toBeOnTheScreen();
    expect(screen.getByText('Queda 1 semana')).toBeOnTheScreen();
    expect(screen.queryByText('Media maratón')).toBeNull();
  });

  it('asks the range to the API and re-queries when it changes', async () => {
    render(<Progress />);
    await screen.findByText('Aún no tienes medidas');

    fireEvent.press(screen.getByText('4 semanas'));

    expect(mockGetProgress).toHaveBeenLastCalledWith({
      from: expect.stringMatching(/^\d{4}-\d{2}-\d{2}$/),
    });
    expect(mockGetProgress).toHaveBeenCalledTimes(2);
  });

  it('registers a measurement from the sheet and reloads', async () => {
    render(<Progress />);
    await screen.findByText('Aún no tienes medidas');

    fireEvent.press(screen.getByText('Registrar medida'));
    fireEvent.changeText(screen.getByLabelText('Peso (kg)'), '78,4');
    fireEvent.press(screen.getByText('Guardar medida'));

    expect(mockCreateMeasurement).toHaveBeenCalledWith({
      date: expect.stringMatching(/^\d{4}-\d{2}-\d{2}$/),
      weight: 78.4,
    });
    await waitFor(() => expect(mockListMeasurements).toHaveBeenCalledTimes(2));
  });
});
