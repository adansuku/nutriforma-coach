import * as Haptics from 'expo-haptics';
import { Platform } from 'react-native';
import { hapticLight, hapticSuccess } from '@/lib/haptics';

jest.mock('expo-haptics', () => ({
  impactAsync: jest.fn(() => Promise.resolve()),
  notificationAsync: jest.fn(() => Promise.resolve()),
  ImpactFeedbackStyle: { Light: 'light' },
  NotificationFeedbackType: { Success: 'success' },
}));

const impact = Haptics.impactAsync as jest.Mock;
const notification = Haptics.notificationAsync as jest.Mock;

function onPlatform(os: typeof Platform.OS, run: () => void) {
  const original = Platform.OS;
  Object.defineProperty(Platform, 'OS', { value: os, configurable: true });
  try {
    run();
  } finally {
    Object.defineProperty(Platform, 'OS', { value: original, configurable: true });
  }
}

describe('haptics', () => {
  beforeEach(() => jest.clearAllMocks());

  it('gives a light tap and a success pattern on a phone', () => {
    onPlatform('ios', () => {
      hapticLight();
      hapticSuccess();
    });

    expect(impact).toHaveBeenCalledWith('light');
    expect(notification).toHaveBeenCalledWith('success');
  });

  it('does nothing on web', () => {
    onPlatform('web', () => {
      hapticLight();
      hapticSuccess();
    });

    expect(impact).not.toHaveBeenCalled();
    expect(notification).not.toHaveBeenCalled();
  });

  it('swallows a rejected or throwing native call', async () => {
    impact.mockReturnValueOnce(Promise.reject(new Error('no engine')));
    notification.mockImplementationOnce(() => {
      throw new Error('module missing');
    });

    onPlatform('android', () => {
      expect(() => hapticLight()).not.toThrow();
      expect(() => hapticSuccess()).not.toThrow();
    });
    // Let the rejected promise settle: an unhandled rejection fails the run.
    await Promise.resolve();
  });
});
