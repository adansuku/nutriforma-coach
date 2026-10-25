import { fireEvent, render, screen } from '@testing-library/react-native';
import { PhotoCard } from '@/components/ui/photo-card';

describe('PhotoCard', () => {
  it('exposes the title and chip as the accessible label', () => {
    const onPress = jest.fn();
    render(
      <PhotoCard imageUrl={null} title="Pollo al horno" chipLabel="Microbiota" onPress={onPress} />
    );

    fireEvent.press(screen.getByRole('button', { name: 'Pollo al horno. Microbiota' }));
    expect(onPress).toHaveBeenCalled();
  });

  it('renders without a chip or an image', () => {
    render(<PhotoCard imageUrl={null} title="Sentadilla" />);
    expect(screen.getByText('Sentadilla')).toBeOnTheScreen();
  });

  it('paints the brand monogram when there is no photo', () => {
    render(<PhotoCard imageUrl={null} title="Sentadilla" />);

    // Hidden from assistive tech on purpose: the card title is the label.
    expect(screen.getByText('N', { includeHiddenElements: true })).toBeOnTheScreen();
  });

  it('falls back to the monogram when the photo fails to load', () => {
    render(<PhotoCard imageUrl="https://example.test/broken.jpg" title="Sentadilla" />);

    fireEvent(screen.getByTestId('photo'), 'error', { nativeEvent: { error: 'boom' } });

    expect(screen.getByText('N', { includeHiddenElements: true })).toBeOnTheScreen();
    expect(screen.getByText('Sentadilla')).toBeOnTheScreen();
  });

  it('does not paint the monogram when there is a photo', () => {
    render(<PhotoCard imageUrl="https://images.unsplash.com/photo-1" title="Sentadilla" />);

    expect(screen.queryByText('N', { includeHiddenElements: true })).toBeNull();
  });
});
