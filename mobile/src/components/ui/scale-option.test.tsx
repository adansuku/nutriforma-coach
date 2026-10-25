import { fireEvent, render, screen } from '@testing-library/react-native';
import { ScaleOption } from '@/components/ui/scale-option';

describe('ScaleOption', () => {
  it('reads the text and the level, never a bare number', () => {
    render(<ScaleOption label="Alta" level={4} selected={false} onPress={() => {}} />);
    expect(screen.getByRole('radio', { name: 'Alta, 4 de 5' })).toBeOnTheScreen();
  });

  it('marks and reports the selected state', () => {
    const onPress = jest.fn();
    render(<ScaleOption label="Normal" level={3} selected onPress={onPress} />);

    fireEvent.press(screen.getByRole('radio', { name: 'Normal, 3 de 5' }));
    expect(onPress).toHaveBeenCalled();
    expect(screen.getByRole('radio', { name: 'Normal, 3 de 5' })).toBeSelected();
  });
});
