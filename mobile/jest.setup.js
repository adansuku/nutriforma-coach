// Jest setup, loaded after the test framework is installed (setupFilesAfterEnv).
// @testing-library/react-native v13 ships its matchers and auto-cleanup by
// default, so nothing extra is required for those.

// api/base-url.ts resolves API_BASE at import time; under the test environment
// (no web/android platform, no Expo hostUri) it hits the dev fallback and logs
// a warning. That warning is expected here and only noise — filter this exact
// message while letting every other console.warn through.
const realWarn = console.warn;
jest.spyOn(console, 'warn').mockImplementation((...args) => {
  if (typeof args[0] === 'string' && args[0].includes('Could not resolve backend host')) {
    return;
  }
  realWarn(...args);
});
