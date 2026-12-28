import React from 'react';
import { render } from '@testing-library/react-native';
import { Circle } from 'react-native-svg';
import { LineChart } from './line-chart';

describe('LineChart', () => {
  it('renders an empty state without crashing when data is empty', () => {
    const { getByText } = render(<LineChart data={[]} color="#18c26a" />);
    expect(getByText('Sin datos todavía')).toBeTruthy();
  });

  it('shows the first and last value with their unit and dates (C17)', () => {
    const data = [
      { date: '2026-01-01', value: 80 },
      { date: '2026-01-08', value: 79 },
      { date: '2026-01-15', value: 78.5 },
    ];
    const { getByText } = render(
      <LineChart data={data} color="#18c26a" formatValue={(value) => `${String(value).replace('.', ',')} kg`} />,
    );
    expect(getByText('80 kg')).toBeTruthy();
    expect(getByText('78,5 kg')).toBeTruthy();
    expect(getByText('1 de enero')).toBeTruthy();
    expect(getByText('15 de enero')).toBeTruthy();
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

  it('keeps every dot, including the first and last, inside the drawing', () => {
    const data = [
      { date: '2026-01-01', value: 80 },
      { date: '2026-01-08', value: 79 },
      { date: '2026-01-15', value: 78.5 },
    ];
    const { UNSAFE_getAllByType } = render(<LineChart data={data} color="#18c26a" height={100} />);
    const dots = UNSAFE_getAllByType(Circle);
    expect(dots).toHaveLength(3);
    for (const { props } of dots) {
      expect(props.cx - props.r).toBeGreaterThanOrEqual(0);
      expect(props.cx + props.r).toBeLessThanOrEqual(300);
      expect(props.cy - props.r).toBeGreaterThanOrEqual(0);
      expect(props.cy + props.r).toBeLessThanOrEqual(100);
    }
  });
});
