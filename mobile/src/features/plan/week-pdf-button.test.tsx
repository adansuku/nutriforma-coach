import { act, fireEvent, render, screen } from '@testing-library/react-native';
import { AccessibilityInfo, Platform } from 'react-native';
import { ApiError } from '@/api/client';
import type { TrainingPlan } from '@/api/plans';
import { openPlanPdf } from './plan-pdf';
import { WeekPdfButton } from './week-pdf-button';

jest.mock('./plan-pdf', () => ({ ...jest.requireActual('./plan-pdf'), openPlanPdf: jest.fn() }));

const mockOpen = openPlanPdf as jest.Mock;
const plan = { id: 't1', starts_on: '2026-10-19', ends_on: '2026-10-25', period: 'current' } as TrainingPlan;
const realOS = Platform.OS;
const setOS = (value: string) => Object.defineProperty(Platform, 'OS', { value, configurable: true });
const SHARE = { name: 'Compartir PDF de la semana' };

describe('WeekPdfButton', () => {
  let announce: jest.SpyInstance;

  beforeEach(() => {
    mockOpen.mockReset().mockResolvedValue(undefined);
    announce = jest.spyOn(AccessibilityInfo, 'announceForAccessibility').mockImplementation(() => {});
    setOS('ios');
  });

  afterEach(() => announce.mockRestore());
  afterAll(() => setOS(realOS));

  it('is busy while the PDF loads and ignores a second tap', async () => {
    let finish = () => {};
    mockOpen.mockReturnValue(new Promise<void>((resolve) => { finish = resolve; }));
    render(<WeekPdfButton plans={[plan, null]} />);

    const button = screen.getByRole('button', SHARE);
    fireEvent.press(button);
    fireEvent.press(button);

    expect(mockOpen).toHaveBeenCalledTimes(1);
    expect(mockOpen).toHaveBeenCalledWith({ from: '2026-10-19', to: '2026-10-25' });
    expect(announce).toHaveBeenCalledWith('Preparando el PDF…');
    expect(screen.getByRole('button', { name: 'Preparando el PDF…', busy: true, disabled: true })).toBeOnTheScreen();

    await act(async () => finish());
    expect(screen.getByRole('button', { ...SHARE, busy: false, disabled: false })).toBeOnTheScreen();
  });

  it('shows and announces the reason of the API, and clears it on retry', async () => {
    mockOpen.mockRejectedValueOnce(new ApiError(422, 'No hay nada planificado en esas fechas.'));
    render(<WeekPdfButton plans={[plan, null]} />);

    await act(async () => { fireEvent.press(screen.getByRole('button', SHARE)); });
    expect(screen.getByRole('alert')).toHaveTextContent('No hay nada planificado en esas fechas.');
    expect(announce).toHaveBeenLastCalledWith('No hay nada planificado en esas fechas.');

    await act(async () => { fireEvent.press(screen.getByRole('button', SHARE)); });
    expect(screen.queryByRole('alert')).toBeNull();
  });

  it.each([new ApiError(500, 'Error de red'), new Error('offline')])('shows a generic error for %s', async (error) => {
    mockOpen.mockRejectedValue(error);
    render(<WeekPdfButton plans={[plan, null]} />);

    await act(async () => { fireEvent.press(screen.getByRole('button', SHARE)); });

    expect(screen.getByRole('alert')).toHaveTextContent('No pudimos preparar el PDF. Inténtalo de nuevo.');
  });

  it('says it opens the PDF on web', () => {
    setOS('web');
    render(<WeekPdfButton plans={[plan, null]} />);

    expect(screen.getByRole('button', { name: 'Abrir PDF de la semana' })).toBeOnTheScreen();
  });
});
