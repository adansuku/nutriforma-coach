import { t } from './index';
import { es } from './es';

describe('i18n', () => {
  it('has a non-empty value for every key', () => {
    for (const [key, value] of Object.entries(es)) {
      expect(value.trim()).not.toBe('');
      expect(value).toBe(value.trim());
      expect(key).toMatch(/^[a-z]+\.[a-zA-Z_.]+$/);
    }
  });

  it('has no duplicate keys', () => {
    const keys = Object.keys(es);

    expect(keys.length).toBe(new Set(keys).size);
  });

  it('substitutes parameters', () => {
    expect(t('hoy.greetingNamed', { name: 'Ada' })).toBe('Hola, Ada');
    expect(t('hoy.workoutMeta', { minutes: 42, count: 6 })).toBe('42 min · 6 ejercicios');
  });

  it('keeps unknown placeholders untouched', () => {
    expect(t('hoy.greetingNamed', {})).toBe('Hola, {name}');
  });

  it('returns the key when it is missing', () => {
    expect(t('nope.missing' as never)).toBe('nope.missing');
  });
});
