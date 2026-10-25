# NUTRI-010: Sistema de diseño claro en la app (tokens + componentes base)

## Story
Como equipo de producto, quiero un sistema visual claro y compartido en la app,
para que las pantallas del rediseño solo compongan piezas ya resueltas en vez de
repetir estilos a mano.

## Goal
`mobile/` tiene tokens (color, tipografía, radios, espaciado, tamaños), fuentes
Barlow/Barlow Condensed cargadas, y un juego pequeño de componentes en
`src/components/ui/` con tests, listo para NUTRI-014…018 y NUTRI-020.

## Context
Hoy cada pantalla define estilos a mano, con texto de 11–15 px y botones de
52 px. El doc de diseño fija valores exactos
(`docs/08-diseno/diseno-y-ux.md §Sistema visual claro`) que el tema actual
(`constants/theme.ts`) no refleja: nombres y valores de color distintos, sin
escala tipográfica y sin componentes compartidos.

## Scope
### In scope
- `constants/theme.ts`: tokens del doc (`background`, `surface`, `border`,
  `track`, `ink`, `inkMuted`, `green`, `greenText`, `greenSoft`, `draft`) +
  `Typography`, `Radius`, `Spacing`, `TouchTarget`, `ButtonHeight`.
- Fuentes Barlow 400/500/600/700 y Barlow Condensed 700 con `expo-font`.
- `src/components/ui/`: `Button` (primary/secondary/tertiary), `Card`,
  `PhotoCard`, `Chip`, `ProgressRing`, `ProgressBar`, `StepBar`, `ScaleOption`,
  `ScreenHeader`; rehacer `Field` y `OptionGroup` sobre los tokens.
- Tab bar propia: icono + etiqueta, 4 pestañas, indicador píldora `greenSoft`,
  etiqueta "Hoy" en la ruta existente `plan`.
- Migrar las pantallas existentes a los tokens nuevos y a tamaños ≥ 15 px.
- Respetar *Reduce Motion* en animaciones de componentes.
- Tests de render + accesibilidad de los componentes nuevos.

### Out of scope
- Rediseñar pantallas concretas (NUTRI-014…018) y backoffice (NUTRI-020).
- Cambiar el set de iconos (se mantiene `@expo/vector-icons`).
- Tema oscuro como opción de usuario.

## Closed decisions
- **Tema oscuro:** solo claro en MVP 1 (el doc fija `background` siempre
  blanco); `Colors.dark` se conserva con las mismas claves para no romper los
  hooks, pero la app se fija en claro (`userInterfaceStyle: "light"`).
- **Carga de fuentes:** `useFonts` en runtime con `@expo-google-fonts/barlow` y
  `@expo-google-fonts/barlow-condensed`. El config plugin de `expo-font`
  requeriría prebuild y no aplica en Expo Go/web (doc SDK 57).
- **Iconos:** se mantienen los `Ionicons` `-outline` ya instalados (trazo fino,
  sin dependencia nueva); el doc pide "SVG trazo 2 px" pero no nombra librería.
- **Tab bar:** componente propio pasado a `<Tabs tabBar>` (el `Tabs` de
  expo-router no dibuja indicador en píldora). No se renombra la ruta
  `plan.tsx`: solo la etiqueta visible pasa a "Hoy" (evita romper deep links).
- **Migración de tokens:** se renombran las claves a las del doc y se actualizan
  todos los usos; no se dejan alias deprecados.
- **Peso tipográfico:** Barlow se carga por familia+peso (las variantes no
  responden a `fontWeight` en Android); los componentes usan familias
  explícitas, no `fontWeight`.

## Expected behavior
- Normal: cualquier pantalla nueva compone `Button`, `Card`, `Chip`… sin hex ni
  tamaños sueltos; el texto de cuerpo mide 17 px y el botón primario 56 px.
- Edge: si la fuente no carga, la app sigue renderizando con la del sistema
  (no bloquea el arranque); `ProgressRing`/`ProgressBar` con valor 0 o >1 se
  recortan a 0–1 sin romper.
- Failure: sin `react-native-svg` disponible, los componentes de progreso
  fallan en test → se cubren con los mocks ya presentes en jest-expo.

## Expected output
Código en `mobile/src/{constants,components}`, tab bar en `(app)/_layout.tsx`,
fuentes en `assets/`/`node_modules`, tests en `src/components/ui/*.test.tsx`.

## Success criteria
- Tokens del doc existen con sus valores exactos y ningún componente nuevo usa
  hex.
- Componentes nuevos existen, exportan con nombre, tienen test de render y rol/
  label accesible.
- La tab bar muestra icono + texto y "Hoy" en lugar de "Plan".
- `npm test`, `npm run typecheck` y `npm run lint` verdes.
- Ninguna pantalla existente queda con texto < 15 px.

## Architectural impact
- Affected services: mobile
- Referenced decisions: `navigation-gate-fail-open`, `clinical-logic-single-source-of-truth`
- Requires a new decision?: no

## Verification without automated tests
### Manual flow
1. `cd mobile && npx expo start --web --port 8081 --clear`
2. Entrar con un usuario de demo, recorrer Hoy, Check-in, Progreso, Perfil.
3. En Check-in, comprobar que las escalas 1–5 se ven como texto + barras.

### What to check
- Logs: sin warnings de fuentes no encontradas.
- API/UI: tab bar con 4 pestañas icono+texto, píldora en la activa; botones de
  56 px; cuerpo a 17 px.
- Con *Reduce Motion* activo, ninguna animación de componente se reproduce.

## Risks
- Migración de tokens toca todas las pantallas: se hace por mecánica (rename) y
  se validan los tests de pantalla existentes.
- Las fuentes añaden peso al bundle: solo se cargan 5 variantes.
