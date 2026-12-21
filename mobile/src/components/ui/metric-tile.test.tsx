import type { ReactTestRendererJSON } from 'react-test-renderer';
import { render, screen } from '@testing-library/react-native';
import { StyleSheet } from 'react-native';
import { Colors, Type } from '@/constants/theme';
import { MetricRow, MetricTile } from './metric-tile';

describe('MetricTile', () => {
  it('reads label and value together, label at 15 px, nothing truncated', () => {
    render(
      <MetricRow>
        <MetricTile label="Peso" value="60 kg" />
        <MetricTile label="Series" value="4 × 6" />
      </MetricRow>,
    );

    expect(screen.getByLabelText('Peso: 60 kg')).toBeOnTheScreen();
    expect(screen.getByLabelText('Series: 4 × 6')).toBeOnTheScreen();
    const label = screen.getByText('Peso');
    expect(StyleSheet.flatten(label.props.style).fontSize).toBe(Type.secondary.fontSize);
    expect(label.props.numberOfLines).toBeUndefined();
  });

  it('wraps tiles in the row and takes the background fill on a surface', () => {
    const { toJSON } = render(
      <MetricRow>
        <MetricTile label="Tiempo" value="45 min" onSurface />
      </MetricRow>,
    );
    const row = toJSON() as ReactTestRendererJSON;
    expect(StyleSheet.flatten(row.props.style).flexWrap).toBe('wrap');
    expect(StyleSheet.flatten(screen.getByLabelText('Tiempo: 45 min').props.style).backgroundColor).toBe(
      Colors.light.background,
    );
  });
});
