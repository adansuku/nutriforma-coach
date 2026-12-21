import type { ReactTestRendererJSON } from 'react-test-renderer';
import { render, screen } from '@testing-library/react-native';
import { StyleSheet } from 'react-native';
import { Colors } from '@/constants/theme';
import { Tag } from './tag';

describe('Tag', () => {
  it('is static text, never a button nor selected', () => {
    render(<Tag label="Pádel" />);

    expect(screen.getByText('Pádel')).toBeOnTheScreen();
    expect(screen.queryByRole('button')).toBeNull();
  });

  it('stands out on a surface card with the background fill and a border', () => {
    const { toJSON } = render(<Tag label="Comida" />);
    const box = StyleSheet.flatten((toJSON() as ReactTestRendererJSON).props.style);

    expect(box.backgroundColor).toBe(Colors.light.background);
    expect(box.borderColor).toBe(Colors.light.track);
  });

  it('has a green tone with green text', () => {
    render(<Tag label="Tu entrenador" tone="green" />);
    expect(StyleSheet.flatten(screen.getByText('Tu entrenador').props.style).color).toBe(Colors.light.greenText);
  });
});
