import type { ReactTestRendererJSON } from 'react-test-renderer';
import { render, screen } from '@testing-library/react-native';
import { StyleSheet } from 'react-native';
import { Brand, Radius, Type } from '@/constants/theme';
import { BrandMark } from './brand-mark';

describe('BrandMark', () => {
  it('draws the N on green with the large radius, decorative by default', () => {
    const { toJSON } = render(<BrandMark />);
    const mark = toJSON() as ReactTestRendererJSON;
    const style = StyleSheet.flatten(mark.props.style);

    expect(style).toMatchObject({ width: 56, height: 56, borderRadius: Radius.lg, backgroundColor: Brand.green });
    expect(mark.props.accessible).toBe(false);
    expect(StyleSheet.flatten(screen.getByText('N', { includeHiddenElements: true }).props.style).fontSize).toBe(
      Type.subtitle.fontSize,
    );
  });

  it('grows to the title type and can carry a name', () => {
    render(<BrandMark size={80} accessibilityLabel="Nutriforma" />);

    expect(screen.getByRole('image', { name: 'Nutriforma' })).toBeOnTheScreen();
    expect(StyleSheet.flatten(screen.getByText('N').props.style).fontSize).toBe(Type.title.fontSize);
  });
});
