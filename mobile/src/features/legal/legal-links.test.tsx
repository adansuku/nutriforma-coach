import { Linking } from 'react-native';
import { fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import { LegalLinks } from './legal-links';
import { LEGAL_URLS } from './legal';

describe('LegalLinks', () => {
  afterEach(() => jest.restoreAllMocks());

  it('opens the terms and the privacy policy', () => {
    const open = jest.spyOn(Linking, 'openURL').mockResolvedValue(true);
    render(<LegalLinks />);

    fireEvent.press(screen.getByRole('button', { name: 'Términos de uso' }));
    fireEvent.press(screen.getByRole('button', { name: 'Política de privacidad' }));

    expect(open).toHaveBeenCalledWith(LEGAL_URLS.terms);
    expect(open).toHaveBeenCalledWith(LEGAL_URLS.privacy);
  });

  it('says so when a link cannot be opened', async () => {
    jest.spyOn(Linking, 'openURL').mockRejectedValue(new Error('no handler'));
    render(<LegalLinks />);

    fireEvent.press(screen.getByRole('button', { name: 'Términos de uso' }));

    expect(await screen.findByText(/No pudimos abrir el enlace/)).toBeOnTheScreen();
    await waitFor(() => expect(screen.getByRole('alert')).toBeOnTheScreen());
  });
});
