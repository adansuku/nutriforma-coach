import React from 'react';
import { fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import Progress from '@/app/(app)/progress';
import * as measurementsApi from '@/api/measurements';

jest.mock('@/api/measurements');

const mockListMeasurements = measurementsApi.listMeasurements as jest.Mock;
const mockGetProgress = measurementsApi.getProgress as jest.Mock;
const mockCreateMeasurement = measurementsApi.createMeasurement as jest.Mock;

const emptySeries = { weight: [], adherence: [], performance: [], energy: [] };

describe('Progress screen', () => {
  beforeEach(() => {
    jest.clearAllMocks();
  });

  it('shows the empty state when there are no measurements yet', async () => {
    mockListMeasurements.mockResolvedValue([]);
    mockGetProgress.mockResolvedValue(emptySeries);

    render(<Progress />);

    await waitFor(() => expect(screen.getByText('Aún no tienes medidas')).toBeTruthy());
    expect(screen.getByText('Registra tu primera medida')).toBeTruthy();
  });

  it('shows the weight chart card when there is data', async () => {
    mockListMeasurements.mockResolvedValue([{ id: 'm1', date: '2026-01-12', weight: 78.4 }]);
    mockGetProgress.mockResolvedValue({
      ...emptySeries,
      weight: [{ date: '2026-01-12', value: 78.4 }],
    });

    render(<Progress />);

    await waitFor(() => expect(screen.getByText('Peso')).toBeTruthy());
    expect(screen.queryByText('Aún no tienes medidas')).toBeNull();
  });

  it('does not show a card for a series with no data', async () => {
    mockListMeasurements.mockResolvedValue([{ id: 'm1', date: '2026-01-12', weight: 78.4 }]);
    mockGetProgress.mockResolvedValue({
      ...emptySeries,
      weight: [{ date: '2026-01-12', value: 78.4 }],
    });

    render(<Progress />);

    await waitFor(() => expect(screen.getByText('Peso')).toBeTruthy());
    expect(screen.queryByText('Adherencia')).toBeNull();
  });

  it('submitting a new measurement re-fetches and reflects the updated series', async () => {
    mockListMeasurements.mockResolvedValueOnce([]);
    mockGetProgress.mockResolvedValueOnce(emptySeries);
    mockCreateMeasurement.mockResolvedValue({ id: 'm1', date: '2026-01-12', weight: 80 });
    mockListMeasurements.mockResolvedValueOnce([{ id: 'm1', date: '2026-01-12', weight: 80 }]);
    mockGetProgress.mockResolvedValueOnce({
      ...emptySeries,
      weight: [{ date: '2026-01-12', value: 80 }],
    });

    render(<Progress />);
    await waitFor(() => expect(screen.getByText('Registra tu primera medida')).toBeTruthy());

    fireEvent.changeText(screen.getByLabelText('Peso (kg)'), '80');
    fireEvent.press(screen.getByText('Guardar medida'));

    await waitFor(() => expect(screen.getByText('Peso')).toBeTruthy());
    expect(mockCreateMeasurement).toHaveBeenCalledWith(expect.objectContaining({ weight: 80 }));
    expect(mockGetProgress).toHaveBeenCalledTimes(2);
  });

  it('shows a generic error message when saving fails', async () => {
    mockListMeasurements.mockResolvedValue([]);
    mockGetProgress.mockResolvedValue(emptySeries);
    mockCreateMeasurement.mockRejectedValue(new Error('network'));

    render(<Progress />);
    await waitFor(() => expect(screen.getByText('Registra tu primera medida')).toBeTruthy());

    fireEvent.changeText(screen.getByLabelText('Peso (kg)'), '80');
    fireEvent.press(screen.getByText('Guardar medida'));

    await waitFor(() =>
      expect(screen.getByText('No pudimos guardar tu medida. Revisa los datos e inténtalo de nuevo.')).toBeTruthy(),
    );
  });
});
