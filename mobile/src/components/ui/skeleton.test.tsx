import { render, screen } from '@testing-library/react-native';
import * as Reanimated from 'react-native-reanimated';
import { Skeleton, SkeletonBlock, SkeletonCard, SkeletonList, SkeletonMetric } from './skeleton';

describe('Skeleton', () => {
  it.each([
    ['card', <SkeletonCard key="c" />],
    ['list', <SkeletonList key="l" rows={4} />],
    ['metric', <SkeletonMetric key="m" />],
    [
      'custom',
      <Skeleton key="s">
        <SkeletonBlock width={120} />
      </Skeleton>,
    ],
  ])('announces the %s preset once as busy "Cargando…"', (_name, element) => {
    render(element);

    const loading = screen.getByLabelText('Cargando…');
    expect(loading).toBeBusy();
    expect(screen.getAllByLabelText('Cargando…')).toHaveLength(1);
  });

  it('renders the requested number of list rows', () => {
    const { toJSON } = render(<SkeletonList rows={5} />);
    const container = toJSON() as { children: unknown[] };
    expect(container.children).toHaveLength(5);
  });

  it('stays static under Reduce Motion', () => {
    const spy = jest.spyOn(Reanimated, 'useReducedMotion').mockReturnValue(true);
    const repeat = jest.spyOn(Reanimated, 'withRepeat');
    render(<SkeletonCard />);

    expect(repeat).not.toHaveBeenCalled();
    spy.mockRestore();
    repeat.mockRestore();
  });

  it('pulses otherwise', () => {
    const repeat = jest.spyOn(Reanimated, 'withRepeat');
    render(<SkeletonMetric />);

    expect(repeat).toHaveBeenCalled();
    repeat.mockRestore();
  });
});
