import { ButtonHeight, Colors, Spacing, TouchTarget, Type } from '@/constants/theme';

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
