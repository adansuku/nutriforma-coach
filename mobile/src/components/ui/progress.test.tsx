import { render, screen } from '@testing-library/react-native';
import { ProgressBar } from '@/components/ui/progress-bar';
import { ProgressRing } from '@/components/ui/progress-ring';
import { StepBar } from '@/components/ui/step-bar';

describe('ProgressRing', () => {
  it('reports its value to assistive tech', () => {
    render(<ProgressRing value={0.4} label="Adherencia" />);
    expect(screen.getByRole('progressbar', { name: 'Adherencia' })).toHaveAccessibilityValue({
      min: 0,
      max: 100,
      now: 40,
    });
  });

  it('clamps out-of-range values', () => {
    render(<ProgressRing value={1.8} label="Adherencia" />);
    expect(screen.getByLabelText('Adherencia')).toHaveAccessibilityValue({ now: 100 });
  });

  it('treats NaN as zero', () => {
    render(<ProgressRing value={Number.NaN} label="Adherencia" />);
    expect(screen.getByLabelText('Adherencia')).toHaveAccessibilityValue({ now: 0 });
  });
});

describe('ProgressBar', () => {
  it('reports its value and clamps negatives', () => {
    render(<ProgressBar value={-1} label="Cumplimiento" />);
    expect(screen.getByRole('progressbar', { name: 'Cumplimiento' })).toHaveAccessibilityValue({
      now: 0,
    });
  });
});

describe('StepBar', () => {
  it('announces the current step', () => {
    render(<StepBar steps={6} current={2} />);
    expect(screen.getByRole('progressbar', { name: 'Paso 2 de 6' })).toBeOnTheScreen();
  });

  it('keeps the current step inside the range', () => {
    render(<StepBar steps={3} current={9} />);
    expect(screen.getByLabelText('Paso 3 de 3')).toBeOnTheScreen();
  });
});
