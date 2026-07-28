import React from 'react';
import { render } from '@testing-library/react-native';
import { LineChart } from './line-chart';

describe('LineChart', () => {
  it('renders an empty state without crashing when data is empty', () => {
    const { getByText } = render(<LineChart data={[]} color="#18c26a" />);
    expect(getByText('Sin datos todavía')).toBeTruthy();
  });

  it('renders a single point without crashing (no line to draw)', () => {
    const { UNSAFE_root } = render(
      <LineChart data={[{ date: '2026-01-01', value: 80 }]} color="#18c26a" />,
    );
    expect(UNSAFE_root).toBeTruthy();
  });

  it('renders multiple points without crashing', () => {
    const data = [
      { date: '2026-01-01', value: 80 },
      { date: '2026-01-08', value: 79 },
      { date: '2026-01-15', value: 78.5 },
    ];
    const { UNSAFE_root } = render(<LineChart data={data} color="#18c26a" />);
    expect(UNSAFE_root).toBeTruthy();
  });

  it('does not crash when every value is identical (zero range)', () => {
    const data = [
      { date: '2026-01-01', value: 80 },
      { date: '2026-01-08', value: 80 },
    ];
    const { UNSAFE_root } = render(<LineChart data={data} color="#18c26a" />);
    expect(UNSAFE_root).toBeTruthy();
  });
});
