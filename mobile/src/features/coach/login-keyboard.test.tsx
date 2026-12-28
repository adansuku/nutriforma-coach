import React from 'react';
import { TextInput } from 'react-native';
import { fireEvent, render, screen, waitFor } from '@testing-library/react-native';
import Login from '@/app/login';

const mockReplace = jest.fn();
const mockSignIn = jest.fn();
const mockSignUp = jest.fn();
let mockParams: Record<string, string> = {};

jest.mock('expo-router', () => ({
  useRouter: () => ({ replace: mockReplace }),
  useLocalSearchParams: () => mockParams,
}));
jest.mock('@/auth/context', () => ({ useAuth: () => ({ signIn: mockSignIn, signUp: mockSignUp }) }));

const submitEditing = (label: string) => fireEvent(screen.getByLabelText(label), 'submitEditing');

describe('login keyboard (NUTRI-105)', () => {
  // Host inputs under jest share this prototype method.
  const focus = jest.spyOn((TextInput as unknown as { prototype: { focus: () => void } }).prototype, 'focus');

  beforeEach(() => {
    jest.clearAllMocks();
    mockParams = {};
  });

  it('moves name → email → password and creates the account from the password', async () => {
    mockParams = { mode: 'register' };
    mockSignUp.mockResolvedValue(undefined);
    render(<Login />);

    expect(screen.getByLabelText('Nombre').props.returnKeyType).toBe('next');
    expect(screen.getByLabelText('Correo electrónico').props.returnKeyType).toBe('next');
    expect(screen.getByLabelText('Contraseña').props.returnKeyType).toBe('go');

    fireEvent.changeText(screen.getByLabelText('Nombre'), 'Luis');
    submitEditing('Nombre');
    expect(focus).toHaveBeenCalledTimes(1);
    fireEvent.changeText(screen.getByLabelText('Correo electrónico'), 'luis@x.com');
    submitEditing('Correo electrónico');
    expect(focus).toHaveBeenCalledTimes(2);
    expect(mockSignUp).not.toHaveBeenCalled();

    fireEvent.changeText(screen.getByLabelText('Contraseña'), 'secret123');
    fireEvent.press(screen.getByRole('checkbox', { name: /Acepto el tratamiento de mis datos/ }));
    submitEditing('Contraseña');

    await waitFor(() => expect(mockReplace).toHaveBeenCalledWith('/'));
    expect(mockSignUp).toHaveBeenCalledWith('luis@x.com', 'secret123', 'Luis', undefined);
  });

  it('signs in from the password and ignores a second submit in flight', async () => {
    let finish: () => void = () => {};
    mockSignIn.mockReturnValue(new Promise<void>((resolve) => { finish = resolve; }));
    render(<Login />);
    fireEvent.changeText(screen.getByLabelText('Correo electrónico'), 'ana@x.com');
    fireEvent.changeText(screen.getByLabelText('Contraseña'), 'secret123');

    submitEditing('Contraseña');
    submitEditing('Contraseña');

    expect(mockSignIn).toHaveBeenCalledTimes(1);
    finish();
    await waitFor(() => expect(mockReplace).toHaveBeenCalledTimes(1));
  });

  it('has no password placeholder that looks like a typed value', () => {
    render(<Login />);
    expect(screen.getByLabelText('Contraseña').props.placeholder).toBeUndefined();
  });
});
