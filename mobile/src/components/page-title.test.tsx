import React from 'react';
import { Platform, Text } from 'react-native';
import { render, screen } from '@testing-library/react-native';
import { PAGE_TITLE_KEYS, PageTitle, pageTitle } from '@/components/page-title';

declare const __dirname: string;
type Entry = { name: string; isDirectory: () => boolean };
const { readdirSync } = jest.requireActual<{
  readdirSync: (dir: string, options: { withFileTypes: true }) => Entry[];
}>('fs');

let mockSegments: string[] = [];
jest.mock('expo-router', () => ({ useSegments: () => mockSegments }));
jest.mock('expo-router/head', () => ({
  __esModule: true,
  default: ({ children }: { children: React.ReactElement<{ children: string }> }) => {
    const { Text: MockText } = jest.requireActual('react-native');
    return <MockText>{children.props.children}</MockText>;
  },
}));

function routeFiles(dir: string, prefix = ''): string[] {
  return readdirSync(dir, { withFileTypes: true }).flatMap((entry) => {
    if (entry.isDirectory()) return routeFiles(`${dir}/${entry.name}`, `${prefix}${entry.name}/`);
    const name = entry.name.replace(/\.tsx$/, '');
    return name.startsWith('_') || name.startsWith('+') ? [] : [`${prefix}${name}`];
  });
}

describe('PageTitle', () => {
  const os = Platform.OS;
  afterEach(() => {
    Platform.OS = os;
  });

  it('has a title for every route of src/app', () => {
    const routes = routeFiles(`${__dirname}/../app`).map((file) =>
      file.split('/').filter((s) => !s.startsWith('(') && s !== 'index').join('/'),
    );
    expect(routes.filter((route) => !PAGE_TITLE_KEYS[route])).toEqual([]);
  });

  it('builds «<screen> · Nutriforma», ignoring groups', () => {
    expect(pageTitle(['(app)', 'plan'])).toBe('Hoy · Nutriforma');
    expect(pageTitle(['join', '[code]'])).toBe('Invitación · Nutriforma');
    expect(pageTitle(['forgot-password'])).toBe('Recuperar contraseña · Nutriforma');
    expect(pageTitle(['reset-password'])).toBe('Nueva contraseña · Nutriforma');
    expect(pageTitle(['unknown'])).toBe('Nutriforma');
  });

  it('follows the route on web', () => {
    Platform.OS = 'web';
    mockSegments = ['login'];
    const { rerender } = render(<PageTitle />);
    expect(screen.getByText('Acceso · Nutriforma')).toBeTruthy();

    mockSegments = ['(app)', 'profile'];
    rerender(<PageTitle />);
    expect(screen.getByText('Perfil · Nutriforma')).toBeTruthy();
  });

  it('renders nothing on native', () => {
    render(<Text><PageTitle /></Text>);
    expect(screen.queryByText(/Nutriforma/)).toBeNull();
  });
});
