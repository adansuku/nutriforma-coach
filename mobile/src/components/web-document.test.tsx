import React from 'react';
import { StyleSheet, View } from 'react-native';
import { render, screen } from '@testing-library/react-native';
import Root from '@/app/+html';
import RootLayout from '@/app/_layout';
import NotFound from '@/app/+not-found';
import { AppMaxWidth } from '@/constants/theme';

// Web document of the static export (NUTRI-105).
const { renderToStaticMarkup } = jest.requireActual<{
  renderToStaticMarkup: (element: React.ReactElement) => string;
}>('react-dom/server.node');

const mockReplace = jest.fn();
jest.mock('expo-router', () => ({
  useSegments: () => ['login'],
  useRouter: () => ({ replace: mockReplace }),
  Stack: Object.assign(() => null, { Screen: () => null }),
}));
jest.mock('expo-router/head', () => ({ __esModule: true, default: () => null }));
jest.mock('expo-router/html', () => ({ ScrollViewStyleReset: () => null }));
// Fonts never finish loading, as during the static render.
jest.mock('@expo-google-fonts/barlow', () => ({ useFonts: () => [false, null] }));
jest.mock('expo-splash-screen', () => ({ preventAutoHideAsync: () => Promise.resolve(), hideAsync: () => Promise.resolve() }));
jest.mock('@/auth/context', () => ({ AuthProvider: () => null }));

let mockTitleSegments: (readonly string[] | undefined)[] = [];
jest.mock('@/components/page-title', () => ({
  PageTitle: ({ segments }: { segments?: readonly string[] }) => {
    mockTitleSegments.push(segments);
    return null;
  },
}));

describe('web document', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockTitleSegments = [];
  });

  it('declares the document language as Spanish', () => {
    expect(renderToStaticMarkup(<Root>x</Root>)).toMatch(/^<html lang="es">/);
  });

  it('renders the title while the fonts are still loading', () => {
    render(<RootLayout />);

    expect(mockTitleSegments).toEqual([undefined]);
  });

  it('titles the unknown-address screen as not found and offers a way out', () => {
    render(<NotFound />);

    expect(mockTitleSegments).toEqual([['+not-found']]);
    screen.getByRole('button', { name: 'Ir al inicio' });
  });
});

describe('app width cap (NUTRI-072)', () => {
  it('centres a full-height column of at most 560px at the root', () => {
    render(<RootLayout />);

    const [page, column] = screen.UNSAFE_getAllByType(View).map((node) => StyleSheet.flatten(node.props.style));
    expect(AppMaxWidth).toBe(560);
    expect(page).toMatchObject({ flex: 1 });
    expect(column).toMatchObject({ flex: 1, width: '100%', maxWidth: AppMaxWidth, alignSelf: 'center' });
  });
});
