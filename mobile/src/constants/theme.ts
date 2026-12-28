/**
 * Nutriforma theme — clear visual system (v2, October 2026).
 *
 * Single source of truth for the tokens in
 * `docs/08-diseno/diseno-y-ux.md §Sistema visual claro`. Components must not
 * hardcode hex values or font sizes: they consume `Colors`, `Type`, `Radius`
 * and `Spacing` from here.
 *
 * The app ships light-only in MVP 1 (the doc fixes a white background). The
 * `dark` map keeps the same keys so the theme hooks stay generic and a future
 * dark mode is a mapping exercise, not a refactor.
 */

import '@/global.css';

export const Colors = {
  light: {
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
    draftBg: '#fff6ea',
    draftChip: '#fdecd6',
    draftText: '#8a4a06',
    danger: '#d14343',
    // Danger as text or icon on `surface` (AA 6:1) and the soft fill behind a
    // danger notice; `danger` alone is 4.2:1 on surface, below AA for text.
    dangerText: '#b42323',
    dangerSoft: '#fdecec',
    // A day or session that was not fulfilled (streak, compliance). Muted and
    // warm, never red: it informs, it does not punish. 3.9:1 on background,
    // 3.6:1 on surface (non-text UI minimum 3:1).
    missed: '#9a7b5b',
    // Edge of a control that has no fill yet: the ring of a pending check and
    // the off track of a switch (NUTRI-113, B25, A50). Non-text UI needs 3:1:
    // 4.0:1 on background, 3.6:1 on surface. `track` (1.2:1) is only for the
    // empty part of bars and rings, never for the outline of a control.
    control: '#76837c',
    overlay: 'rgba(12, 26, 18, 0.45)',
  },
  dark: {
    background: '#0f1712',
    surface: '#17211a',
    border: '#223029',
    track: '#223029',
    ink: '#e9f0ea',
    inkMuted: '#a7b3aa',
    green: '#18c26a',
    greenText: '#3fd68a',
    greenSoft: '#14301f',
    greenSoftStrong: '#1a3d28',
    onGreen: '#0c1a12',
    draftBg: '#2a1f10',
    draftChip: '#3a2a12',
    draftText: '#f0b063',
    danger: '#f87171',
    dangerText: '#fca5a5',
    dangerSoft: '#3a1717',
    missed: '#c9a988',
    control: '#8a978f',
    overlay: 'rgba(0, 0, 0, 0.55)',
  },
} as const;

// Fixed brand values, for the few places that need a colour outside a themed
// component (activity indicators, chart series, SVG strokes).
export const Brand = {
  green: Colors.light.green,
  greenText: Colors.light.greenText,
  greenSoft: Colors.light.greenSoft,
  ink: Colors.light.ink,
  surface: Colors.light.surface,
  onGreen: Colors.light.onGreen,
  danger: Colors.light.danger,
  missed: Colors.light.missed,
} as const;

// Barlow ships one family file per weight; Android ignores `fontWeight` for
// custom fonts, so the weight is chosen through the family name.
export const FontFamily = {
  body: 'Barlow_400Regular',
  bodyMedium: 'Barlow_500Medium',
  bodySemiBold: 'Barlow_600SemiBold',
  bodyBold: 'Barlow_700Bold',
  heading: 'BarlowCondensed_700Bold',
} as const;

export const Type = {
  /** 40 px condensed — screen hero titles. */
  display: { fontFamily: FontFamily.heading, fontSize: 40, lineHeight: 44 },
  /** 32 px condensed — section titles and big numbers. */
  title: { fontFamily: FontFamily.heading, fontSize: 32, lineHeight: 36 },
  /** 26 px condensed — card titles. */
  subtitle: { fontFamily: FontFamily.heading, fontSize: 26, lineHeight: 30 },
  /** 72 px condensed — hero metrics (kcal, weight). */
  metric: { fontFamily: FontFamily.heading, fontSize: 72, lineHeight: 76 },
  /** 17 px — default body copy. */
  body: { fontFamily: FontFamily.body, fontSize: 17, lineHeight: 24 },
  bodyMedium: { fontFamily: FontFamily.bodyMedium, fontSize: 17, lineHeight: 24 },
  bodyStrong: { fontFamily: FontFamily.bodySemiBold, fontSize: 17, lineHeight: 24 },
  /** 15 px — secondary copy, the documented minimum. */
  secondary: { fontFamily: FontFamily.body, fontSize: 15, lineHeight: 22 },
  secondaryStrong: { fontFamily: FontFamily.bodySemiBold, fontSize: 15, lineHeight: 22 },
  /** 14 px — tab bar labels only (other text is 15 px minimum, audit T6). */
  label: { fontFamily: FontFamily.bodySemiBold, fontSize: 14, lineHeight: 18 },
  /**
   * 17 px with a roomier line — numbered instructions (exercise technique,
   * recipe method) read at arm's length. Replaces the loose 20 px of the steps.
   */
  step: { fontFamily: FontFamily.bodyMedium, fontSize: 17, lineHeight: 26 },
  /** 14 px bold — ONLY the number inside a counter badge (`IconButton`). */
  badge: { fontFamily: FontFamily.bodyBold, fontSize: 14, lineHeight: 18 },
} as const;

export const Radius = {
  sm: 12,
  md: 16,
  lg: 20,
  pill: 999,
} as const;

// 4 pt grid. `half` (2) is off-grid and only for hairline nudges (bar gaps,
// icon optical alignment); `screen` is the documented side margin of every
// screen (sistema-visual.md §Radios y espaciado).
export const Spacing = {
  half: 2,
  one: 4,
  two: 8,
  three: 16,
  four: 24,
  five: 32,
  six: 64,
  screen: 20,
} as const;

/** Widest the app gets on large screens (desktop web, tablets); centred. */
export const AppMaxWidth = 560;
/**
 * Narrower measure for the single-column access screens (welcome, login,
 * forgot/reset password, not found): a form reads better at ~460 px. Every
 * other screen, the messages thread and the coach screen included, uses
 * `AppMaxWidth` (audit T11).
 */
export const AuthMaxWidth = 460;
/** Documented minimum touch target (44–48 px). */
export const TouchTarget = 48;
/** Documented primary button height (56–60 px). */
export const ButtonHeight = 56;

/**
 * Motion durations in ms (sistema-visual.md §Movimiento): 150–250, always
 * ease-out. `fast` for press feedback and small swaps, `base` for content
 * that appears (reveal, sheet), `slow` for celebrations. Nothing reads these
 * directly: `useMotion` (hooks/use-motion.ts) returns 0 under Reduce Motion.
 */
export const Motion = { fast: 150, base: 220, slow: 250 } as const;
export type MotionToken = keyof typeof Motion;

/**
 * Press and disabled feedback (NUTRI-113, T2, A9). One pressed opacity for
 * every control; a disabled control is clearly lighter, so it never looks like
 * one being pressed, and also carries `accessibilityState.disabled`.
 */
export const Pressed = { opacity: 0.7 } as const;
export const Disabled = { opacity: 0.4 } as const;

/**
 * Keyboard focus ring on web (T7): a 2 px `ink` outline drawn outside the
 * control, only when focus comes from the keyboard (`:focus-visible`).
 */
export const FocusRing = { width: 2, offset: 2 } as const;
