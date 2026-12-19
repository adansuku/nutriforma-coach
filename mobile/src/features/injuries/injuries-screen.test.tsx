import React from 'react';
import { fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import Injuries from '@/app/(app)/injuries';
import * as injuriesApi from '@/api/injuries';
import { Colors } from '@/constants/theme';

jest.mock('@/api/injuries');

const mockListInjuries = injuriesApi.listInjuries as jest.Mock;
const mockCreateInjury = injuriesApi.createInjury as jest.Mock;
const mockDeleteInjury = injuriesApi.deleteInjury as jest.Mock;

// "Añadir lesión" appears twice (card title + button) whenever the form is
// shown, and a zone chip's label ("Rodilla") duplicates any list row for
// that same zone — helpers below pick the interactive element explicitly.
function addInjuryButton() {
  return screen.getAllByText('Añadir lesión')[1];
}

function zoneChip(label: string) {
  return screen.getAllByText(label)[0];
}

describe('Injuries screen', () => {
  beforeEach(() => {
    jest.clearAllMocks();
  });

  it('shows the empty state when there are no injuries yet', async () => {
    mockListInjuries.mockResolvedValue([]);

    render(<Injuries />);

    await waitFor(() => expect(screen.getByText('Aún no tienes lesiones registradas')).toBeTruthy());
    expect(screen.getAllByText('Añadir lesión').length).toBeGreaterThan(0);
  });

  it('shows the list of injuries with the translated zone label', async () => {
    mockListInjuries.mockResolvedValue([{ id: 'i1', profile_id: 'p1', area: 'rodilla', note: 'molestia leve' }]);

    render(<Injuries />);

    await waitFor(() => expect(screen.getByText('molestia leve')).toBeTruthy());
    expect(screen.getAllByText('Rodilla').length).toBeGreaterThan(0);
    expect(screen.queryByText('Aún no tienes lesiones registradas')).toBeNull();
  });

  it('adding an injury refetches the list and shows the notice', async () => {
    mockListInjuries.mockResolvedValueOnce([]);
    mockCreateInjury.mockResolvedValue({ id: 'i1', profile_id: 'p1', area: 'rodilla', note: null });
    mockListInjuries.mockResolvedValueOnce([{ id: 'i1', profile_id: 'p1', area: 'rodilla', note: null }]);

    render(<Injuries />);
    await waitFor(() => expect(addInjuryButton()).toBeTruthy());

    fireEvent.press(zoneChip('Rodilla'));
    fireEvent.press(addInjuryButton());

    await waitFor(() => expect(mockCreateInjury).toHaveBeenCalledWith({ area: 'rodilla', note: undefined }));
    await waitFor(() => expect(screen.getByText('Se aplicará en tu próxima generación de plan.')).toBeTruthy());
    expect(mockListInjuries).toHaveBeenCalledTimes(2);
  });

  it('deleting an injury removes it from the list after refetch', async () => {
    mockListInjuries.mockResolvedValueOnce([{ id: 'i1', profile_id: 'p1', area: 'rodilla', note: null }]);
    mockDeleteInjury.mockResolvedValue(undefined);
    mockListInjuries.mockResolvedValueOnce([]);

    render(<Injuries />);
    await waitFor(() => expect(screen.getByText('Eliminar')).toBeTruthy());

    fireEvent.press(screen.getByText('Eliminar'));

    await waitFor(() => expect(mockDeleteInjury).toHaveBeenCalledWith('i1'));
    await waitFor(() => expect(screen.getByText('Aún no tienes lesiones registradas')).toBeTruthy());
  });

  it('shows a generic error message when saving fails', async () => {
    mockListInjuries.mockResolvedValue([]);
    mockCreateInjury.mockRejectedValue(new Error('network'));

    render(<Injuries />);
    await waitFor(() => expect(addInjuryButton()).toBeTruthy());

    fireEvent.press(zoneChip('Rodilla'));
    fireEvent.press(addInjuryButton());

    await waitFor(() =>
      expect(screen.getByText('No pudimos guardar la lesión. Revisa los datos e inténtalo de nuevo.')).toBeTruthy(),
    );
  });

  it('shows a retry option when the initial list fails to load', async () => {
    mockListInjuries.mockRejectedValueOnce(new Error('network'));
    mockListInjuries.mockResolvedValueOnce([]);

    render(<Injuries />);

    await waitFor(() => expect(screen.getByText('No pudimos cargar tus lesiones')).toBeTruthy());

    fireEvent.press(screen.getByText('Reintentar'));

    await waitFor(() => expect(screen.getByText('Aún no tienes lesiones registradas')).toBeTruthy());
    expect(mockListInjuries).toHaveBeenCalledTimes(2);
  });

  it('disables adding while a deletion is in flight', async () => {
    mockListInjuries.mockResolvedValueOnce([{ id: 'i1', profile_id: 'p1', area: 'rodilla', note: null }]);
    let resolveDelete: () => void = () => {};
    mockDeleteInjury.mockReturnValue(new Promise<void>((resolve) => { resolveDelete = resolve; }));

    render(<Injuries />);
    await waitFor(() => expect(screen.getByText('Eliminar')).toBeTruthy());

    fireEvent.press(zoneChip('Rodilla'));
    fireEvent.press(screen.getByText('Eliminar'));

    // Deletion in flight: pressing "Añadir lesión" must not call createInjury.
    await waitFor(() => expect(mockDeleteInjury).toHaveBeenCalled());
    fireEvent.press(addInjuryButton());
    expect(mockCreateInjury).not.toHaveBeenCalled();

    mockListInjuries.mockResolvedValueOnce([]);
    resolveDelete();
    await waitFor(() => expect(screen.getByText('Aún no tienes lesiones registradas')).toBeTruthy());
  });

  it('paints idle zone chips against the surface card', async () => {
    mockListInjuries.mockResolvedValue([]);

    render(<Injuries />);

    const chip = await screen.findByRole('radio', { name: 'Rodilla' });
    expect(chip).toHaveStyle({ backgroundColor: Colors.light.background });
  });
});
