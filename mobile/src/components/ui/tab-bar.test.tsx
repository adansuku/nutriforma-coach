import { StyleSheet } from 'react-native';
import { fireEvent, render, screen } from '@testing-library/react-native';
import { SafeAreaProvider } from 'react-native-safe-area-context';
import { TabBar } from '@/components/ui/tab-bar';

const navigate = jest.fn();
const emit = jest.fn(() => ({ defaultPrevented: false }));

const routes = [
  { key: 'plan-key', name: 'plan' },
  { key: 'checkin-key', name: 'checkin' },
  { key: 'progress-key', name: 'progress' },
  { key: 'profile-key', name: 'profile' },
  // Registered with `href: null`: present in the navigator state but must
  // never be rendered as a tab.
  { key: 'edit-profile-key', name: 'edit-profile' },
  { key: 'injuries-key', name: 'injuries' },
  { key: 'messages-key', name: 'messages' },
  { key: 'training-key', name: 'training/[id]' },
];

function propsAt(name: string) {
  return {
    state: { index: routes.findIndex((route) => route.name === name), routes },
    navigation: { navigate, emit },
  };
}

const props = propsAt('plan');

function renderBar(at: ReturnType<typeof propsAt> = props) {
  return render(
    <SafeAreaProvider
      initialMetrics={{
        frame: { x: 0, y: 0, width: 390, height: 844 },
        insets: { top: 0, left: 0, right: 0, bottom: 0 },
      }}
    >
      <TabBar {...at} />
    </SafeAreaProvider>
  );
}

describe('TabBar', () => {
  beforeEach(() => {
    navigate.mockClear();
    emit.mockClear();
  });

  it('shows the four tabs with icon and text, Hoy instead of Plan', () => {
    renderBar();
    ['Hoy', 'Check-in', 'Progreso', 'Perfil'].forEach((label) => {
      expect(screen.getByRole('tab', { name: label })).toBeOnTheScreen();
    });
  });

  it('never renders routes hidden with href: null', () => {
    renderBar();
    expect(screen.getAllByRole('tab')).toHaveLength(4);
    expect(screen.queryByRole('tab', { name: 'edit-profile' })).toBeNull();
    expect(screen.queryByRole('tab', { name: 'injuries' })).toBeNull();
  });

  it('marks the active tab as selected', () => {
    renderBar();
    expect(screen.getByRole('tab', { name: 'Hoy' })).toBeSelected();
    expect(screen.getByRole('tab', { name: 'Progreso' })).not.toBeSelected();
  });

  it.each([
    ['injuries', 'Perfil'],
    ['edit-profile', 'Perfil'],
    ['messages', 'Hoy'],
    ['training/[id]', 'Hoy'],
  ])('marks the parent tab on the hidden route %s', (route, parent) => {
    renderBar(propsAt(route));
    expect(screen.getByRole('tab', { name: parent })).toBeSelected();
    expect(screen.getAllByRole('tab').filter((tab) => tab.props.accessibilityState?.selected)).toHaveLength(1);
  });

  it('paints the active pill on the parent tab of a hidden route', () => {
    renderBar(propsAt('injuries'));
    const pill = StyleSheet.flatten(screen.getByText('Perfil').parent?.parent?.props.style);
    expect(pill.backgroundColor).toBeDefined();
    const idle = StyleSheet.flatten(screen.getByText('Hoy').parent?.parent?.props.style);
    expect(idle.backgroundColor).toBeUndefined();
  });

  it('goes to the parent tab when it is pressed from a hidden child', () => {
    renderBar(propsAt('injuries'));
    fireEvent.press(screen.getByRole('tab', { name: 'Perfil' }));
    expect(navigate).toHaveBeenCalledWith('profile');
  });

  it('does not navigate when the current tab is pressed again', () => {
    renderBar();
    fireEvent.press(screen.getByRole('tab', { name: 'Hoy' }));
    expect(emit).toHaveBeenCalled();
    expect(navigate).not.toHaveBeenCalled();
  });

  it('navigates to another tab on press', () => {
    renderBar();
    fireEvent.press(screen.getByRole('tab', { name: 'Progreso' }));
    expect(navigate).toHaveBeenCalledWith('progress');
  });

  it('does nothing when the press is prevented', () => {
    emit.mockReturnValueOnce({ defaultPrevented: true });
    renderBar();
    fireEvent.press(screen.getByRole('tab', { name: 'Perfil' }));
    expect(navigate).not.toHaveBeenCalled();
  });

  it('stacks icon over label and keeps each label on one line', () => {
    renderBar();
    const label = screen.getByText('Check-in');
    expect(label.props.numberOfLines).toBe(1);
    const pill = StyleSheet.flatten(label.parent?.parent?.props.style);
    expect(pill.flexDirection ?? 'column').toBe('column');
  });
});
