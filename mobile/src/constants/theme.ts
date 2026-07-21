/**
 * Nutriforma theme — flat 2026 look: white canvas, vivid green accent,
 * forest-green deep tones. Matches the admin and the sales mockup.
 */

import '@/global.css';

import { Platform } from 'react-native';

const green = '#18c26a';
const greenDeep = '#10a659';
const forest = '#16241c';

export const Brand = {
  green,
  greenDeep,
  greenSoft: '#e3f7ec',
  forest,
  draft: '#e69a3c',
} as const;

export const Colors = {
  light: {
    text: '#17231b',
    textSecondary: '#8a978c',
    background: '#ffffff',
    backgroundElement: '#f4f6f4',
    backgroundSelected: '#e3f7ec',
    tint: green,
    border: '#eef1ee',
  },
  dark: {
    text: '#e9f0ea',
    textSecondary: '#7e8c81',
    background: '#0f1712',
    backgroundElement: '#17211a',
    backgroundSelected: '#14301f',
    tint: green,
    border: '#223029',
  },
} as const;

export type ThemeColor = keyof typeof Colors.light & keyof typeof Colors.dark;

export const Fonts = Platform.select({
  ios: {
    sans: 'system-ui',
    serif: 'ui-serif',
    rounded: 'ui-rounded',
    mono: 'ui-monospace',
  },
  default: {
    sans: 'normal',
    serif: 'serif',
    rounded: 'normal',
    mono: 'monospace',
  },
  web: {
    sans: 'var(--font-display)',
    serif: 'var(--font-serif)',
    rounded: 'var(--font-rounded)',
    mono: 'var(--font-mono)',
  },
});

export const Spacing = {
  half: 2,
  one: 4,
  two: 8,
  three: 16,
  four: 24,
  five: 32,
  six: 64,
} as const;

export const BottomTabInset = Platform.select({ ios: 50, android: 80 }) ?? 0;
export const MaxContentWidth = 800;
