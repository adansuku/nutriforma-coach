// react-native-reanimated 4's native worklets runtime (a separate package,
// react-native-worklets) can't initialize under jest-expo's test environment,
// and neither package's own bundled mock avoids a real native-module import
// chain (reanimated/mock.js re-imports the real worklets initializers;
// react-native-worklets has no `exports` map exposing its own mock subpath).
// Stub only what app code actually uses instead of relying on either
// library's mock file.
jest.mock('react-native-reanimated', () => {
  const React = require('react');
  const { View } = require('react-native');

  const chainable = () => {
    const fn = () => chainable();
    fn.duration = () => chainable();
    fn.delay = () => chainable();
    fn.springify = () => chainable();
    fn.easing = () => chainable();
    return fn;
  };

  // Declarative keyframe animations (hooks/use-motion.ts presets). Keeps the
  // definition so tests can read what an animation does.
  class Keyframe {
    constructor(definitions) {
      this.definitions = definitions;
    }
    duration(ms) {
      this.durationMs = ms;
      return this;
    }
    delay() {
      return this;
    }
  }

  const identity = (t) => t;
  const Easing = {
    linear: identity,
    ease: identity,
    quad: identity,
    cubic: identity,
    out: () => identity,
    in: () => identity,
    inOut: () => identity,
    bezier: () => identity,
  };

  return {
    __esModule: true,
    default: {
      View,
      Text: require('react-native').Text,
      ScrollView: require('react-native').ScrollView,
      Image: require('react-native').Image,
      createAnimatedComponent: (Component) => Component,
    },
    useReducedMotion: () => false,
    useSharedValue: (initial) => {
      const shared = { value: initial };
      shared.get = () => shared.value;
      shared.set = (next) => {
        shared.value = typeof next === 'function' ? next(shared.value) : next;
      };
      return shared;
    },
    useAnimatedStyle: (fn) => fn(),
    withTiming: (toValue) => toValue,
    withSpring: (toValue) => toValue,
    withRepeat: (animation) => animation,
    cancelAnimation: () => {},
    Keyframe,
    Easing,
    FadeIn: chainable(),
    FadeInDown: chainable(),
    FadeOut: chainable(),
    SlideInDown: chainable(),
    SlideInLeft: chainable(),
    SlideOutDown: chainable(),
  };
});
