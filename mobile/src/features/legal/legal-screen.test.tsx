import { render, screen } from '@testing-library/react-native';
import LegalScreen from '@/app/(app)/legal';
import * as legal from './legal';

jest.mock('expo-router', () => ({ useRouter: () => ({ back: jest.fn(), replace: jest.fn(), canGoBack: () => true }) }));
jest.mock('@/auth/context', () => ({ useAuth: () => ({ user: { id: 'u1' } }) }));
jest.mock('./legal', () => ({ ...jest.requireActual('./legal'), loadAcceptance: jest.fn() }));

describe('Legal screen', () => {
  it('keeps the disclaimer and links reachable, with the acceptance date', async () => {
    (legal.loadAcceptance as jest.Mock).mockResolvedValue({ version: 1, accepted_at: '2026-12-18T10:00:00Z' });
    render(<LegalScreen />);

    expect(screen.getByText(/No diagnostica, previene ni trata enfermedades/)).toBeOnTheScreen();
    expect(screen.getByRole('button', { name: 'Términos de uso' })).toBeOnTheScreen();
    expect(screen.getByRole('button', { name: 'Política de privacidad' })).toBeOnTheScreen();
    expect(await screen.findByText(/Aceptado el/)).toBeOnTheScreen();
  });
});
