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
});
