import { fireEvent, render, screen } from '@testing-library/react-native';
import NotFound from '@/app/+not-found';

const mockReplace = jest.fn();
const mockBack = jest.fn();
let mockCanGoBack = true;

jest.mock('expo-router', () => ({
  useSegments: () => ['+not-found'],
  useRouter: () => ({ replace: mockReplace, back: mockBack, canGoBack: () => mockCanGoBack }),
}));
jest.mock('expo-router/head', () => ({ __esModule: true, default: () => null }));
jest.mock('@expo/vector-icons', () => ({ Ionicons: () => null }));

// A29: an unknown address explains what happened and offers «Volver» and «Ir al inicio».
describe('not found', () => {
  beforeEach(() => {
    jest.clearAllMocks();
    mockCanGoBack = true;
  });

  it('explains what happened', () => {
    render(<NotFound />);

    expect(screen.getByRole('header', { name: 'No encontramos esta página' })).toBeOnTheScreen();
    expect(screen.getByText(/El enlace está mal escrito o la página ya no existe/)).toBeOnTheScreen();
  });

  it('goes home', () => {
    render(<NotFound />);

    fireEvent.press(screen.getByRole('button', { name: 'Ir al inicio' }));
    expect(mockReplace).toHaveBeenCalledWith('/');
  });

  it('goes back to the previous screen', () => {
    render(<NotFound />);

    fireEvent.press(screen.getByRole('button', { name: 'Volver' }));
    expect(mockBack).toHaveBeenCalledTimes(1);
  });

  it('«Volver» leads home when the address was opened directly', () => {
    mockCanGoBack = false;
    render(<NotFound />);

    fireEvent.press(screen.getByRole('button', { name: 'Volver' }));
    expect(mockReplace).toHaveBeenCalledWith('/');
    expect(mockBack).not.toHaveBeenCalled();
  });
});
