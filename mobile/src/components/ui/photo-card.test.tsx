import { fireEvent, render, screen } from '@testing-library/react-native';
import { PHOTO_ASPECT, PhotoCard } from '@/components/ui/photo-card';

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

  it('paints a placeholder with the icon of its kind when there is no photo (B14)', () => {
    render(<PhotoCard imageUrl={null} title="Sentadilla" kind="exercise" />);

    // Hidden from assistive tech on purpose: the card title is the label.
    expect(screen.getByTestId('photo-placeholder', { includeHiddenElements: true })).toBeOnTheScreen();
    expect(screen.queryByText('N', { includeHiddenElements: true })).toBeNull();
    expect(screen.getByText('Sentadilla')).toBeOnTheScreen();
  });

  it('falls back to the placeholder when the photo fails to load', () => {
    render(<PhotoCard imageUrl="https://example.test/broken.jpg" title="Sentadilla" />);

    fireEvent(screen.getByTestId('photo'), 'error', { nativeEvent: { error: 'boom' } });

    expect(screen.getByTestId('photo-placeholder', { includeHiddenElements: true })).toBeOnTheScreen();
    expect(screen.getByText('Sentadilla')).toBeOnTheScreen();
  });

  it('does not paint the placeholder when there is a photo', () => {
    render(<PhotoCard imageUrl="https://images.unsplash.com/photo-1" title="Sentadilla" />);

    expect(screen.queryByTestId('photo-placeholder', { includeHiddenElements: true })).toBeNull();
  });

  it('keeps the shared photo ratio unless a height is given', () => {
    const { rerender } = render(<PhotoCard imageUrl={null} title="Avena" />);
    expect(screen.getByText('Avena').parent?.parent).toHaveStyle({ aspectRatio: PHOTO_ASPECT });

    rerender(<PhotoCard imageUrl={null} title="Avena" height={180} />);
    expect(screen.getByText('Avena').parent?.parent).toHaveStyle({ minHeight: 180 });
  });

  it('gives compact cards up to three lines of title so it is not cut (B14)', () => {
    render(<PhotoCard imageUrl={null} title="Avena de recuperación con plátano y canela" compact />);

    expect(screen.getByText('Avena de recuperación con plátano y canela').props.numberOfLines).toBe(3);
  });
});
