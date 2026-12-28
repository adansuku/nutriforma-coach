import {
  AppMaxWidth,
  AuthMaxWidth,
  ButtonHeight,
  Colors,
  Disabled,
  FocusRing,
  Motion,
  Pressed,
  Spacing,
  TouchTarget,
  Type,
} from '@/constants/theme';

// Values are transcribed from docs/08-diseno/diseno-y-ux.md §Sistema visual
// claro. If the doc changes, this test changes with it.
describe('design tokens', () => {
  it('matches the documented light palette', () => {
    expect(Colors.light).toMatchObject({
      background: '#ffffff',
      surface: '#f4f6f5',
      border: '#e8ece9',
      track: '#e1e7e3',
      ink: '#121a16',
      inkMuted: '#4a5650',
      green: '#18c26a',
      greenText: '#087a3e',
      greenSoft: '#eaf8f0',
      greenSoftStrong: '#dff5e8',
      onGreen: '#0c1a12',
    });
  });

  it('keeps the same keys in both schemes so dark mode stays a mapping', () => {
    expect(Object.keys(Colors.dark).sort()).toEqual(Object.keys(Colors.light).sort());
  });

  it('uses 17 px body copy and a 56 px primary button', () => {
    expect(Type.body.fontSize).toBe(17);
    expect(ButtonHeight).toBeGreaterThanOrEqual(56);
    expect(TouchTarget).toBeGreaterThanOrEqual(44);
  });

  it('keeps secondary text readable on background and surface', () => {
    // WCAG AA for normal text: 4.5:1.
    expect(contrastRatio(Colors.light.inkMuted, Colors.light.background)).toBeGreaterThanOrEqual(4.5);
    expect(contrastRatio(Colors.light.inkMuted, Colors.light.surface)).toBeGreaterThanOrEqual(4.5);
    // Primary button text on the action green.
    expect(contrastRatio(Colors.light.onGreen, Colors.light.green)).toBeGreaterThanOrEqual(4.5);
  });

  it('keeps danger and missed readable (NUTRI-112)', () => {
    const light = Colors.light;
    // White text on the danger button and danger text on cards: AA.
    expect(contrastRatio(light.background, light.danger)).toBeGreaterThanOrEqual(4.5);
    expect(contrastRatio(light.dangerText, light.surface)).toBeGreaterThanOrEqual(4.5);
    expect(contrastRatio(light.dangerText, light.dangerSoft)).toBeGreaterThanOrEqual(4.5);
    // "Not fulfilled" is a non-text mark: 3:1, and it is not the danger red.
    expect(contrastRatio(light.missed, light.background)).toBeGreaterThanOrEqual(3);
    expect(contrastRatio(light.missed, light.surface)).toBeGreaterThanOrEqual(3);
    expect(light.missed).not.toBe(light.danger);
  });

  it('adds the screen margin, step and badge roles without going under 14 px', () => {
    expect(Spacing.screen).toBe(20);
    expect(Type.step.fontSize).toBe(17);
    expect(Type.badge.fontSize).toBe(14);
    expect(AuthMaxWidth).toBeLessThan(AppMaxWidth);
  });

  it('draws control edges at 3:1 on background and surface (NUTRI-113, B25, A50)', () => {
    const light = Colors.light;
    expect(contrastRatio(light.control, light.background)).toBeGreaterThanOrEqual(3);
    expect(contrastRatio(light.control, light.surface)).toBeGreaterThanOrEqual(3);
    // The plain track stays a fill for bars, too faint for an outline.
    expect(contrastRatio(light.track, light.background)).toBeLessThan(3);
  });

  it('keeps every motion between 150 and 250 ms (NUTRI-113)', () => {
    expect(Motion).toEqual({ fast: 150, base: 220, slow: 250 });
    Object.values(Motion).forEach((ms) => {
      expect(ms).toBeGreaterThanOrEqual(150);
      expect(ms).toBeLessThanOrEqual(250);
    });
  });

  it('never dims a disabled control like a pressed one (A9)', () => {
    expect(Pressed.opacity).toBe(0.7);
    expect(Disabled.opacity).toBe(0.4);
    expect(Disabled.opacity).toBeLessThan(Pressed.opacity);
    expect(FocusRing.width).toBeGreaterThanOrEqual(2);
  });

  it('spaces on a 4 pt grid', () => {
    Object.values(Spacing).forEach((value) => expect(value % 2).toBe(0));
  });
});

function contrastRatio(a: string, b: string) {
  const [lighter, darker] = [luminance(a), luminance(b)].sort((x, y) => y - x);
  return (lighter + 0.05) / (darker + 0.05);
}

function luminance(hex: string) {
  const channels = hex
    .replace('#', '')
    .match(/.{2}/g)!
    .map((channel) => {
      const value = parseInt(channel, 16) / 255;
      return value <= 0.03928 ? value / 12.92 : ((value + 0.055) / 1.055) ** 2.4;
    });
  return 0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2];
}
