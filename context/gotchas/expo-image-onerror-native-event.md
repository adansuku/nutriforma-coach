# `expo-image` `onError` en tests necesita `nativeEvent`

`expo-image` envuelve el handler con `withDeprecatedNativeEvent`, así que
`fireEvent` no puede llamarlo sin un evento con forma nativa:

```ts
fireEvent(screen.getByTestId('photo'), 'error', { nativeEvent: { error: 'boom' } });
```

Sin el segundo argumento revienta con `Cannot read properties of undefined
(reading 'nativeEvent')` aunque el componente esté bien. El `testID` tiene que
estar en el `<Image>` (el mock de jest-expo reenvía las props).

Relacionado: para reintentar la carga cuando cambia la URL (FlatList recicla
tarjetas), guarda **qué URL falló** (`failedUrl !== imageUrl`) en vez de un
booleano con `useEffect`; `react-hooks/set-state-in-effect` marca el efecto como
error de lint.
