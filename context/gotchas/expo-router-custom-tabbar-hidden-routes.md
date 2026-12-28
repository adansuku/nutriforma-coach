# Un `tabBar` propio recibe también las rutas con `href: null`

En expo-router (SDK 57), `href: null` **no elimina la ruta** del navegador: la
implementación sustituye el botón por defecto por `() => null` y añade
`tabBarItemStyle: { display: 'none' }`
(`expo-router/build/layouts/TabsClient.js`). Con la tab bar por defecto eso
basta, pero si pasas una `tabBar` propia, `BottomTabView` le entrega el
`state.routes` **completo**, incluidas las rutas ocultas.

Consecuencia real en NUTRI-010: `edit-profile` e `injuries` aparecían como dos
pestañas más, sin label en el mapa de etiquetas y con icono `undefined`.

Fix: la tab bar no debe mapear `state.routes`. Renderiza una lista fija de
pestañas, busca cada una por nombre y calcula el foco con
`state.routes[state.index].key` (no con el índice del array filtrado). Cubierto
por `mobile/src/components/ui/tab-bar.test.tsx`, que pasa 6 rutas y exige 4
pestañas.
