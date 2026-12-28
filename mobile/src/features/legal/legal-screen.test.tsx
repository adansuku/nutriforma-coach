import { fireEvent, render, screen } from '@testing-library/react-native';
import { Linking } from 'react-native';
import LegalScreen from '@/app/(app)/legal';
import * as legal from './legal';

const mockPush = jest.fn();
jest.mock('expo-router', () => ({
  useRouter: () => ({ back: jest.fn(), push: mockPush, replace: jest.fn(), canGoBack: () => true }),
}));
jest.mock('@/auth/context', () => ({ useAuth: () => ({ user: { id: 'u1' } }) }));
jest.mock('./legal', () => ({ ...jest.requireActual('./legal'), loadAcceptance: jest.fn() }));

describe('Legal screen', () => {
  it('keeps the disclaimer and links reachable, with the acceptance date', async () => {
    (legal.loadAcceptance as jest.Mock).mockResolvedValue({ version: 1, accepted_at: '2026-12-18T10:00:00Z' });
    render(<LegalScreen />);

    expect(screen.getByText(/No diagnostica, previene ni trata enfermedades/)).toBeOnTheScreen();
    expect(screen.getByRole('link', { name: 'Términos de uso' })).toBeOnTheScreen();
    expect(screen.getByRole('link', { name: 'Política de privacidad' })).toBeOnTheScreen();
    // Local calendar day in the locale's order (common.dateFormat).
    expect(await screen.findByText('Aceptado el 18/12/2026')).toBeOnTheScreen();
  });

  it('lists the documents as setting rows that say they open outside the app (A54)', async () => {
    (legal.loadAcceptance as jest.Mock).mockResolvedValue(null);
    const openURL = jest.spyOn(Linking, 'openURL').mockResolvedValue(true);
    render(<LegalScreen />);

    const terms = screen.getByRole('link', { name: 'Términos de uso' });
    expect(terms).toHaveProp('accessibilityHint', 'Se abre fuera de la app');
    fireEvent.press(terms);
    expect(openURL).toHaveBeenCalledWith(legal.LEGAL_URLS.terms);

    fireEvent.press(screen.getByRole('button', { name: 'Privacidad y datos' }));
    expect(mockPush).toHaveBeenCalledWith('/(app)/privacy');
    await screen.findByRole('header', { name: 'Documentos' });
  });

  it('says so when a document cannot be opened', async () => {
    (legal.loadAcceptance as jest.Mock).mockResolvedValue(null);
    jest.spyOn(Linking, 'openURL').mockRejectedValue(new Error('no browser'));
    render(<LegalScreen />);

    fireEvent.press(screen.getByRole('link', { name: 'Política de privacidad' }));

    expect(await screen.findByText('No pudimos abrir el enlace. Inténtalo de nuevo más tarde.')).toBeOnTheScreen();
  });
});
