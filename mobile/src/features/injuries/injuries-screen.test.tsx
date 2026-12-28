import React from 'react';
import { fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import Injuries from '@/app/(app)/injuries';
import * as injuriesApi from '@/api/injuries';
import { ApiError } from '@/api/client';
import { Colors } from '@/constants/theme';
import { touchHeight } from '@/components/ui/pressable-test-helpers';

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
    // An InlineNotice: announced through a live region (A42).
    expect(screen.getByLabelText('Se aplicará en tu próxima generación de plan.').props.accessibilityLiveRegion).toBe('polite');
  });

  it('deleting an injury removes it from the list after refetch', async () => {
    mockListInjuries.mockResolvedValueOnce([{ id: 'i1', profile_id: 'p1', area: 'rodilla', note: null }]);
    mockDeleteInjury.mockResolvedValue(undefined);
    mockListInjuries.mockResolvedValueOnce([]);

    render(<Injuries />);
    await waitFor(() => expect(screen.getByText('Eliminar')).toBeTruthy());

    fireEvent.press(screen.getByText('Eliminar'));
    // Destructive: nothing is deleted until the ConfirmBlock is confirmed (A55).
    expect(screen.getByText('¿Eliminar la lesión de Rodilla?')).toBeTruthy();
    expect(mockDeleteInjury).not.toHaveBeenCalled();
    fireEvent.press(screen.getByText('Sí, eliminar'));

    await waitFor(() => expect(mockDeleteInjury).toHaveBeenCalledWith('i1'));
    await waitFor(() => expect(screen.getByText('Aún no tienes lesiones registradas')).toBeTruthy());
    expect(screen.queryByText('¿Eliminar la lesión de Rodilla?')).toBeNull();
  });

  it('cancelling the confirmation keeps the injury', async () => {
    mockListInjuries.mockResolvedValue([{ id: 'i1', profile_id: 'p1', area: 'rodilla', note: null }]);

    render(<Injuries />);
    const remove = await screen.findByRole('button', { name: 'Eliminar la lesión de Rodilla' });
    // A named, ≥ 44 px danger text button with AA contrast (A41).
    expect(touchHeight(remove)).toBeGreaterThanOrEqual(44);
    expect(screen.getByText('Eliminar')).toHaveStyle({ color: Colors.light.dangerText });
    fireEvent.press(remove);
    fireEvent.press(screen.getByText('Cancelar'));

    expect(screen.queryByText('¿Eliminar la lesión de Rodilla?')).toBeNull();
    expect(mockDeleteInjury).not.toHaveBeenCalled();
  });

  it('shows the delete error inside the confirmation and keeps the row', async () => {
    mockListInjuries.mockResolvedValue([{ id: 'i1', profile_id: 'p1', area: 'rodilla', note: null }]);
    mockDeleteInjury.mockRejectedValue(new Error('network'));

    render(<Injuries />);
    fireEvent.press(await screen.findByText('Eliminar'));
    fireEvent.press(screen.getByText('Sí, eliminar'));

    expect(await screen.findByText('No pudimos eliminar la lesión. Inténtalo de nuevo.')).toBeTruthy();
    expect(screen.getByText('¿Eliminar la lesión de Rodilla?')).toBeTruthy();
  });

  it('a failed reload after saving is not reported as a failed save (NUTRI-118)', async () => {
    mockListInjuries.mockResolvedValueOnce([]);
    mockCreateInjury.mockResolvedValue({ id: 'i1', profile_id: 'p1', area: 'rodilla', note: 'molestia' });
    mockListInjuries.mockRejectedValueOnce(new Error('network'));

    render(<Injuries />);
    await waitFor(() => expect(addInjuryButton()).toBeTruthy());

    fireEvent.press(zoneChip('Rodilla'));
    fireEvent.changeText(screen.getByLabelText('Nota (opcional)'), 'molestia');
    fireEvent.press(addInjuryButton());

    // The saved injury is on screen from the create answer, with the success notice.
    expect(await screen.findByText('molestia')).toBeTruthy();
    await waitFor(() => expect(mockListInjuries).toHaveBeenCalledTimes(2));
    expect(screen.getByText('Se aplicará en tu próxima generación de plan.')).toBeTruthy();
    expect(screen.queryByText('No pudimos guardar la lesión. Revisa los datos e inténtalo de nuevo.')).toBeNull();
    expect(mockCreateInjury).toHaveBeenCalledTimes(1);
  });

  it('shows a skeleton while the list loads', () => {
    mockListInjuries.mockReturnValue(new Promise(() => {}));

    render(<Injuries />);

    expect(screen.getByLabelText('Cargando…')).toBeTruthy();
    expect(screen.getByText('Lesiones')).toBeTruthy();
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
    // Announced as an alert (A42).
    expect(screen.getByRole('alert')).toHaveTextContent(/No pudimos guardar la lesión/);
  });

  it('shows a retry option when the initial list fails to load', async () => {
    mockListInjuries.mockRejectedValueOnce(new Error('network'));
    mockListInjuries.mockResolvedValueOnce([]);

    render(<Injuries />);

    await waitFor(() => expect(screen.getByText('No hemos podido cargar esto')).toBeTruthy());
    // Never the add form on a load error.
    expect(screen.queryByText('Añadir lesión')).toBeNull();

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
    fireEvent.press(screen.getByText('Sí, eliminar'));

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

  it('a failed reload after deleting is not reported as a failed delete (NUTRI-118)', async () => {
    mockListInjuries.mockResolvedValueOnce([{ id: 'i1', profile_id: 'p1', area: 'rodilla', note: null }]);
    mockDeleteInjury.mockResolvedValue(undefined);
    mockListInjuries.mockRejectedValueOnce(new Error('network'));

    render(<Injuries />);
    fireEvent.press(await screen.findByText('Eliminar'));
    fireEvent.press(screen.getByText('Sí, eliminar'));

    await waitFor(() => expect(mockListInjuries).toHaveBeenCalledTimes(2));
    // The delete answer already removed the row; the reload failure keeps the list.
    expect(await screen.findByText('Aún no tienes lesiones registradas')).toBeTruthy();
    expect(screen.getByText('Se aplicará en tu próxima generación de plan.')).toBeTruthy();
    expect(screen.queryByText('No pudimos eliminar la lesión. Inténtalo de nuevo.')).toBeNull();
    expect(screen.queryByText('No hemos podido cargar esto')).toBeNull();
    expect(screen.queryByText('¿Eliminar la lesión de Rodilla?')).toBeNull();
    expect(mockDeleteInjury).toHaveBeenCalledTimes(1);
  });

  it('says to check the connection when offline, without the add form', async () => {
    mockListInjuries.mockRejectedValueOnce(new ApiError(0, 'offline', 'offline'));
    mockListInjuries.mockResolvedValueOnce([]);

    render(<Injuries />);

    expect(await screen.findByText('Sin conexión')).toBeTruthy();
    expect(screen.queryByText('Añadir lesión')).toBeNull();
    expect(screen.queryByText('Aún no tienes lesiones registradas')).toBeNull();
    fireEvent.press(screen.getByText('Reintentar'));
    expect(await screen.findByText('Aún no tienes lesiones registradas')).toBeTruthy();
  });
});
