import { fireEvent, render, screen } from '@testing-library/react-native';
import { Colors, Pressed } from '@/constants/theme';
import { MultiOptionGroup } from './multi-option-group';
import { OptionGroup } from './option-group';
import { keyboardFocus, pressableStyle, touchHeight, withPlatform } from './pressable-test-helpers';

// Icons render as a plain view carrying their testID: the font loads
// asynchronously and would update after a test ends.
jest.mock('@expo/vector-icons', () => {
  const { createElement } = jest.requireActual('react');
  const { View } = jest.requireActual('react-native');
  return { Ionicons: ({ testID }: { testID?: string }) => createElement(View, { testID }) };
});

const options = [
  { value: 'lose', label: 'Perder grasa' },
  { value: 'gain', label: 'Ganar músculo' },
];

describe('OptionGroup', () => {
  it('is a labelled radio group whose options report their state', () => {
    const onChange = jest.fn();
    render(<OptionGroup label="Objetivo" options={options} value="gain" onChange={onChange} />);

    expect(screen.getByRole('radio', { name: 'Ganar músculo' })).toBeChecked();
    expect(screen.getByRole('radio', { name: 'Ganar músculo' })).toBeSelected();
    expect(screen.getByRole('radio', { name: 'Perder grasa' })).not.toBeChecked();
    fireEvent.press(screen.getByRole('radio', { name: 'Perder grasa' }));
    expect(onChange).toHaveBeenCalledWith('lose');
  });

  it('marks the chosen option with a tick and a border, not only colour (A10)', () => {
    render(<OptionGroup label="Objetivo" options={options} value="gain" onChange={() => {}} />);

    expect(screen.getAllByTestId('option-check', { includeHiddenElements: true })).toHaveLength(1);
    expect(pressableStyle(screen.getByRole('radio', { name: 'Ganar músculo' }), false).borderColor).toBe(
      Colors.light.greenText,
    );
    expect(pressableStyle(screen.getByRole('radio', { name: 'Perder grasa' }), false).borderColor).toBe('transparent');
  });

  it('is a 48 px target that dims while pressed and shows a web focus ring (A10, T7)', () => {
    withPlatform('web', () => {
      render(<OptionGroup label="Objetivo" options={options} value={null} onChange={() => {}} />);
      const option = screen.getByRole('radio', { name: 'Perder grasa' });

      expect(touchHeight(option)).toBeGreaterThanOrEqual(48);
      expect(pressableStyle(option, false).opacity).toBeUndefined();
      expect(pressableStyle(option, true).opacity).toBe(Pressed.opacity);
      keyboardFocus(option);
      expect(pressableStyle(screen.getByRole('radio', { name: 'Perder grasa' }), false).outlineWidth).toBe(2);
    });
  });
});

describe('MultiOptionGroup selection marks', () => {
  it('ticks every checked option and dims while pressed', () => {
    render(<MultiOptionGroup label="Alergias" options={options} values={['lose', 'gain']} onChange={() => {}} />);

    expect(screen.getAllByTestId('option-check', { includeHiddenElements: true })).toHaveLength(2);
    expect(pressableStyle(screen.getByRole('checkbox', { name: 'Perder grasa' }), true).opacity).toBe(Pressed.opacity);
  });
});
