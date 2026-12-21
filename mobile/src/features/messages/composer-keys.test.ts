import { withPlatform } from '@/components/ui/pressable-test-helpers';
import { composerKeyProps } from './composer-keys';

type Data = { key: string; shiftKey?: boolean; isComposing?: boolean; keyCode?: number };

function press(props: ReturnType<typeof composerKeyProps>, data: Data) {
  const preventDefault = jest.fn();
  props?.onKeyPress({ nativeEvent: data, preventDefault } as never);
  return preventDefault;
}

describe('composerKeyProps (C34)', () => {
  it('adds nothing on a phone: return inserts a newline, the button sends', () => {
    expect(withPlatform('ios', () => composerKeyProps(jest.fn()))).toBeNull();
    expect(withPlatform('android', () => composerKeyProps(jest.fn()))).toBeNull();
  });

  it('sends on Enter on web, without inserting the newline', () => {
    const onSend = jest.fn();
    const props = withPlatform('web', () => composerKeyProps(onSend));

    const preventDefault = press(props, { key: 'Enter' });

    expect(onSend).toHaveBeenCalledTimes(1);
    expect(preventDefault).toHaveBeenCalled();
  });

  it.each([
    ['Shift+Enter, a newline', { key: 'Enter', shiftKey: true }],
    ['Enter while an IME composes', { key: 'Enter', isComposing: true }],
    ['Enter of an IME on older browsers', { key: 'Enter', keyCode: 229 }],
    ['any other key', { key: 'a' }],
  ])('leaves %s to the field', (_name, data) => {
    const onSend = jest.fn();
    const props = withPlatform('web', () => composerKeyProps(onSend));

    const preventDefault = press(props, data);

    expect(onSend).not.toHaveBeenCalled();
    expect(preventDefault).not.toHaveBeenCalled();
  });
});
