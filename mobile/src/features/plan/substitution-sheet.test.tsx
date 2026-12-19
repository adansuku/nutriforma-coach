import { render, screen } from '@testing-library/react-native';
import { StyleSheet, Text } from 'react-native';
import { AppMaxWidth } from '@/constants/theme';
import { SubstitutionSheet } from './substitution-sheet';

describe('SubstitutionSheet', () => {
  it('caps its own width, because web modals render outside the root column', () => {
    render(
      <SubstitutionSheet
        visible
        title="Cambiar ejercicio"
        alternatives={[]}
        reasons={[]}
        busy={false}
        error={null}
        onClose={jest.fn()}
        onConfirm={jest.fn()}
      />,
    );

    let node = screen.UNSAFE_getAllByType(Text)[0].parent;
    while (node && StyleSheet.flatten(node.props.style)?.maxWidth === undefined) node = node.parent;

    expect(AppMaxWidth).toBe(560);
    expect(StyleSheet.flatten(node?.props.style)).toMatchObject({ maxWidth: AppMaxWidth, alignSelf: 'center' });
  });
});
