# NUTRI-010: Sistema de diseño claro en la app (tokens + componentes base)

- **Área:** mobile · **Tipo de rama:** `refactor`
- **Prioridad:** 🔴 alta (base de todo el rediseño: NUTRI-014…018 y NUTRI-020 dependen de esto)

## Problema

La app tiene un tema funcional (`mobile/src/constants/theme.ts`) pero cada
pantalla define sus estilos a mano, el tamaño de texto es pequeño (13–15 px en
muchos sitios), los botones son bajos y no hay componentes compartidos para lo
que el nuevo diseño repite en todas partes (tarjeta con foto, anillo de
progreso, opción de escala, barra de pasos…). Con eso, rediseñar pantalla a
pantalla sale caro y cada una acaba distinta.

## Objetivo

Dejar en `mobile/` el **sistema visual claro** documentado en
`docs/08-diseno/diseno-y-ux.md §Sistema visual claro`: tokens, tipografía y un
juego pequeño de componentes reutilizables, listo para que los tickets de
pantalla solo compongan.

## Alcance

### Dentro
- Tokens nuevos en `constants/theme.ts` (colores, radios, espaciado, tamaños de
  texto) según la tabla del doc. Tema **claro por defecto**.
- Fuentes **Barlow** y **Barlow Condensed** con `expo-font` (ya instalado) —
  comprobar el paquete/forma recomendada en la doc de Expo SDK 57.
- Componentes en `src/components/ui/`: `Button` (primary/secondary/tertiary,
  56–60 px, píldora), `Card`, `PhotoCard` (imagen + chip + velo), `Chip`,
  `ProgressRing`, `ProgressBar`, `StepBar`, `ScaleOption` (texto + barras de
  nivel), `ScreenHeader` (atrás + título).
- Tab bar de 4 pestañas con icono **y** etiqueta, indicador en píldora
  `greenSoft`: Hoy · Check-in · Progreso · Perfil (renombrar "Plan" → "Hoy").
- Rehacer `Button`, `Field` y `OptionGroup` existentes sobre los nuevos tokens
  sin romper las pantallas actuales.
- Respetar *Reduce Motion* en cualquier animación de los componentes.
- Tests de los componentes nuevos (render + accesibilidad básica: rol y label).

### Fuera
- Rediseñar pantallas concretas (NUTRI-014…018).
- Backoffice (NUTRI-020).

## Decisión a cerrar en la spec
- **¿Se mantiene el tema oscuro?** El doc de diseño pedía claro/oscuro; la
  dirección nueva es "muy limpia y clara". Opciones: (a) solo claro en MVP 1,
  (b) claro por defecto + oscuro con los mismos tokens mapeados. Recomendado:
  (a), dejando la estructura de tokens preparada para (b).

## Criterios de aceptación
- Texto de cuerpo a 17 px y botón primario ≥ 56 px en toda la app.
- Los componentes nuevos existen, tienen tests y usan solo tokens (sin hex sueltos).
- La tab bar muestra icono + texto y "Hoy" en lugar de "Plan".
- Las pantallas actuales siguen funcionando (tests verdes).

## Referencias
- `docs/08-diseno/diseno-y-ux.md` (§Sistema visual claro).
- Canvas de diseño (enlace en el doc), artboards Hoy y Check-in para componentes.
- `mobile/AGENTS.md`: leer la doc de Expo SDK 57 antes de tocar código.
