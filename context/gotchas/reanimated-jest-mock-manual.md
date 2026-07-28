# react-native-reanimated no se puede testear con sus propios mock.js en este repo

Cualquier componente que importe `react-native-reanimated` (por ejemplo para
`useReducedMotion`, `FadeIn`, `Animated.View`) rompe bajo Jest con
`TypeError: Cannot read properties of undefined (reading 'loadUnpackers')`,
porque Reanimated 4 delega su runtime nativo en el paquete separado
`react-native-worklets`, y ese módulo nativo no puede inicializarse en el
entorno de test.

Los dos intentos "obvios" con los mocks que las propias librerías incluyen
**no funcionan**:
- `jest.mock('react-native-reanimated', () => require('react-native-reanimated/mock'))`
  falla igual: el `mock.js` de Reanimated re-importa internamente la cadena
  real de `initializers.ts` → `react-native-worklets`.
- Mockear también `react-native-worklets` con
  `require('react-native-worklets/mock')` falla con
  `Cannot find module 'react-native-worklets/mock'`: el `package.json` de ese
  paquete no tiene `exports` map, así que el subpath `mock` no es resoluble
  aunque el fichero exista físicamente en `lib/module/mock.js`.

Fix: **no usar los mocks de las librerías**. Escribir un `jest.mock` manual
mínimo que stubee solo lo que el código de la app realmente usa
(`useReducedMotion`, `useSharedValue`, `useAnimatedStyle`, `withTiming`,
`FadeIn`/`FadeOut` como no-ops encadenables, `Animated.View` como alias de
`View`). Ver `mobile/jest.reanimated-setup.js`, cargado vía `package.json`
→ `jest.setupFiles` (no `setupFilesAfterEnv`, porque el mock debe registrarse
antes de que cualquier módulo importe `react-native-reanimated`).

Introducido en NUTRI-009 (pantalla `/progress`, primer componente testeado
del repo que importa Reanimated).
