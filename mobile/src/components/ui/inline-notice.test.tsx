import { render, screen } from '@testing-library/react-native';
import { InlineNotice } from './inline-notice';

describe('InlineNotice', () => {
  it('is a polite live region for success and info', () => {
    render(<InlineNotice tone="success" message="Guardado." />);

    const notice = screen.getByLabelText('Guardado.');
    expect(notice).toHaveProp('accessibilityLiveRegion', 'polite');
    expect(screen.queryByRole('alert')).toBeNull();
  });

  it('is an alert for danger and reads the title with the message', () => {
    render(<InlineNotice tone="danger" title="No se guardó" message="Inténtalo de nuevo." />);

    expect(screen.getByRole('alert')).toHaveProp('accessibilityLabel', 'No se guardó. Inténtalo de nuevo.');
    expect(screen.getByText('No se guardó')).toBeOnTheScreen();
  });

  it('defaults to the info tone', () => {
    render(<InlineNotice message="Se aplicará en tu próximo plan." />);
    expect(screen.getByText('Se aplicará en tu próximo plan.')).toBeOnTheScreen();
  });
});
