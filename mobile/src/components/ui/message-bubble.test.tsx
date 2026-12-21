import type { ReactTestRendererJSON } from 'react-test-renderer';
import { render, screen } from '@testing-library/react-native';
import { StyleSheet, Text } from 'react-native';
import { Colors } from '@/constants/theme';
import { MessageBubble } from './message-bubble';

describe('MessageBubble', () => {
  it('reads my message as one sentence, aligned right on greenSoftStrong', () => {
    const { toJSON } = render(<MessageBubble body="Hecho" time="10:42" mine />);

    expect(screen.getByLabelText('Tú: Hecho. 10:42')).toBeOnTheScreen();
    expect(screen.getByText('10:42')).toBeOnTheScreen();
    const row = toJSON() as ReactTestRendererJSON;
    expect(StyleSheet.flatten(row.props.style).justifyContent).toBe('flex-end');
    expect(StyleSheet.flatten((row.children![0] as ReactTestRendererJSON).props.style).backgroundColor).toBe(Colors.light.greenSoftStrong);
  });

  it('names the author of the other side, or "Tu entrenador"', () => {
    const { rerender } = render(<MessageBubble body="¿Qué tal?" time="9:00" mine={false} author="Laura" />);
    expect(screen.getByLabelText('Laura: ¿Qué tal?. 9:00')).toBeOnTheScreen();

    rerender(<MessageBubble body="¿Qué tal?" time="9:00" mine={false} />);
    expect(screen.getByLabelText('Tu entrenador: ¿Qué tal?. 9:00')).toBeOnTheScreen();
  });

  it('renders extra content under the text', () => {
    render(
      <MessageBubble body="Mira esto" time="9:00" mine={false}>
        <Text>Sobre tu entreno</Text>
      </MessageBubble>,
    );
    expect(screen.getByText('Sobre tu entreno')).toBeOnTheScreen();
  });
});
