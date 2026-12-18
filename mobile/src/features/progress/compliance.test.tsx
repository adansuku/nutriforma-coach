import React from 'react';
import { render, screen } from '@testing-library/react-native';
import { ComplianceBlocks, StreakBlock, WeekDots, dayLabel } from './compliance';

const week = [
  { date: '2026-12-14', status: 'fulfilled' as const },
  { date: '2026-12-15', status: 'missed' as const },
  { date: '2026-12-16', status: 'none' as const },
  { date: '2026-12-17', status: 'pending' as const },
  { date: '2026-12-18', status: 'future' as const },
  { date: '2026-12-19', status: 'future' as const },
  { date: '2026-12-20', status: 'future' as const },
];

describe('compliance components', () => {
  it('describes every status in words', () => {
    expect(dayLabel(week[0])).toBe('lunes: cumplido');
    expect(dayLabel(week[1])).toBe('martes: no cumplido');
    expect(dayLabel(week[2])).toBe('miércoles: sin plan');
    expect(dayLabel(week[3])).toBe('jueves: pendiente hoy');
    expect(dayLabel(week[4])).toBe('viernes: por venir');
  });

  it('renders seven dots', () => {
    render(<WeekDots days={week} />);
    expect(screen.getAllByTestId(/compliance-dot-/)).toHaveLength(7);
  });

  it('renders nothing without data', () => {
    const { toJSON } = render(<StreakBlock compliance={undefined} />);
    expect(toJSON()).toBeNull();
  });

  it('shows the singular streak and hides the number at zero', () => {
    const base = { week, weeks: [], workouts_done: 0, has_data: true };
    const { rerender } = render(<StreakBlock compliance={{ ...base, streak: 1 }} />);
    expect(screen.getByText('1 día seguido')).toBeOnTheScreen();

    rerender(<StreakBlock compliance={{ ...base, streak: 0 }} />);
    expect(screen.queryByText(/seguid/)).toBeNull();
    expect(screen.getAllByTestId(/compliance-dot-/)).toHaveLength(7);
  });

  it('only draws a fill for weeks with a percent', () => {
    render(
      <ComplianceBlocks
        compliance={{
          streak: 0, week: [], workouts_done: 1, has_data: true,
          weeks: [
            { week_start: '2026-12-07', planned_days: 5, fulfilled_days: 4, percent: 80, workouts_planned: 1, workouts_done: 1 },
            { week_start: '2026-12-14', planned_days: 0, fulfilled_days: 0, percent: null, workouts_planned: 0, workouts_done: 0 },
          ],
        }}
      />,
    );
    expect(screen.getAllByTestId('compliance-bar-fill')).toHaveLength(1);
    expect(screen.getByText('1 en las últimas 8 semanas')).toBeOnTheScreen();
  });
});
