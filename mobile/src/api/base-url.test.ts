import { resolveApiBase } from './base-url';

describe('resolveApiBase', () => {
  it('prefers EXPO_PUBLIC_API_BASE over everything', () => {
    expect(
      resolveApiBase({ env: 'https://api.nutriforma.app', platform: 'android', hostUri: '10.0.0.5:8081' }),
    ).toBe('https://api.nutriforma.app');
  });

  it('uses localhost on web', () => {
    expect(resolveApiBase({ platform: 'web' })).toBe('http://localhost:5002');
  });

  it('uses localhost on the iOS simulator (no hostUri)', () => {
    expect(resolveApiBase({ platform: 'ios' })).toBe('http://localhost:5002');
  });

  it('derives the LAN host on a physical iOS device from hostUri, forcing port 5002', () => {
    expect(
      resolveApiBase({ platform: 'ios', hostUri: '192.168.1.42:8081' }),
    ).toBe('http://192.168.1.42:5002');
  });

  it('uses 10.0.2.2 on the Android emulator even with a hostUri', () => {
    expect(resolveApiBase({ platform: 'android', hostUri: '192.168.1.42:8081' })).toBe('http://10.0.2.2:5002');
  });

  it('falls back to localhost when no host can be resolved', () => {
    expect(resolveApiBase({ platform: 'ios', isDev: false })).toBe('http://localhost:5002');
  });
});
