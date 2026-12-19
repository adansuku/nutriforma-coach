# Sistema visual — valores exactos

**Versión 2.1 — 2026-10-25.** Complementa `diseno-y-ux.md §Sistema visual claro`
con los números que ese documento dejaba como rango. Fuente de verdad para
`mobile/src/constants/theme.ts` y, en lo que aplique, para el backoffice.

## Color (tema claro, único en MVP 1)

| Token | Valor | Uso |
|---|---|---|
| `background` | `#ffffff` | Fondo de pantalla |
| `surface` | `#f4f6f5` | Tarjetas, campos, botón terciario |
| `border` | `#e8ece9` | Solo separadores |
| `track` | `#e1e7e3` | Fondo de barras y anillos |
| `ink` | `#121a16` | Texto principal, botón secundario |
| `inkMuted` | `#4a5650` | Texto secundario (≥ 4.5:1 sobre blanco y surface) |
| `green` | `#18c26a` | Única acción / progreso / selección |
| `greenText` | `#087a3e` | Enlaces y texto verde |
| `greenSoft` | `#eaf8f0` | Fondo de selección, píldora del tab activo |
| `greenSoftStrong` | `#dff5e8` | Chip activo, opción de escala seleccionada |
| `onGreen` | `#0c1a12` | Texto sobre `green` |
| `draftBg` / `draftChip` / `draftText` | `#fff6ea` / `#fdecd6` / `#8a4a06` | Contenido IA en borrador |
| `danger` | `#d14343` | Errores de formulario |
| `overlay` | `rgba(12,26,18,.45)` | Velo bajo texto sobre foto |

Sin degradados decorativos. Sin sombras salvo la barra flotante. Sin emoji como
icono.

## Tipografía

Dos familias: **Barlow Condensed 700** (`FontFamily.heading`) para títulos y
cifras; **Barlow 400/500/600/700** para todo lo demás. Cada peso es una familia
distinta (`Barlow_400Regular`…); nunca se usa `fontWeight` con fuente custom
(Android lo ignora).

| Rol | Tamaño / interlineado | Familia |
|---|---|---|
| `display` | 40 / 44 | Condensed 700 |
| `title` | 32 / 36 | Condensed 700 |
| `subtitle` | 26 / 30 | Condensed 700 |
| `metric` | 72 / 76 | Condensed 700 |
| `body` | 17 / 24 | Barlow 400 |
| `bodyMedium` | 17 / 24 | Barlow 500 |
| `bodyStrong` | 17 / 24 | Barlow 600 |
| `secondary` | 15 / 22 | Barlow 400 |
| `secondaryStrong` | 15 / 22 | Barlow 600 |
| `label` | 14 / 18 | Barlow 600 |

Reglas duras:
- Cuerpo **17 px**; secundario **15 px** mínimo. Los **14 px** están reservados
  a las etiquetas del tab bar.
- Títulos en frase normal, nunca mayúsculas sostenidas. Los *eyebrows*
  (etiqueta encima de un título) sí van en mayúsculas, 15 px, `letterSpacing 1`.
- Cifras grandes siempre `metric` o `subtitle`, nunca sueltas en `body`.

## Radios y espaciado

| Token | Valor | Uso |
|---|---|---|
| `Radius.sm` | 12 | Campos compactos, celdas de macro |
| `Radius.md` | 16 | Bloques internos, hojas |
| `Radius.lg` | 20 | Tarjetas |
| `Radius.pill` | 999 | Botones, chips, tab bar |

Rejilla de **4 pt**: 4, 8, 16, 24, 32, 64 (`Spacing.one`…`six`).
Márgenes de pantalla **20**; separación entre bloques **16**; padding de tarjeta
**16**; separación entre secciones **24**.

## Componentes

| Componente | Especificación |
|---|---|
| `Button` primary | Alto 56, píldora, `green` + `onGreen`, texto 17/600 |
| `Button` secondary | Alto 56, `ink` + `background` |
| `Button` tertiary | Alto 56, `surface` + `ink`, sin borde |
| `Field` | Alto mínimo 56, `surface`, radio 16, texto 17, label 15/600 |
| `Chip` | Padding 16×8, píldora, 14/600; activo `greenSoftStrong` + `greenText` |
| `Card` | `surface`, radio 20, padding 16, gap 8 |
| `PhotoCard` | Foto `cover`, velo `overlay`, título 26 blanco, chip arriba-izq |
| `ProgressRing` | Trazo 8, `track` de fondo, `green` de avance, label centrado 26 |
| `ProgressBar` | Alto 8, `track` de fondo, `green`, radio píldora |
| `StepBar` | Segmentos de 4 px, gap 4, `green` hasta el paso actual |
| `ScaleOption` | Alto mín. 52, texto 17/500 + 5 barras de nivel (6–18 px) |
| `ScreenHeader` | Atrás 48×48 (icono 24) + título 32; área táctil ≥ 48 |
| `TabBar` | 4 pestañas, icono 22 sobre etiqueta 14 en una sola línea, píldora `greenSoft` en la activa |
| Ancho máximo | 560 (`AppMaxWidth`), centrado; también las hojas modales |

Objetivo táctil mínimo **48×48**. Iconos siempre con texto o
`accessibilityLabel`.

## Movimiento

- 150–250 ms, `ease-out`. Nada decorativo.
- Siempre respetar *Reduce Motion*: si está activo, duración 0 y sin
  desplazamientos (solo cambio de opacidad o ninguno).
- Animaciones permitidas: transición entre pantallas, feedback al marcar hecho,
  entrada de foto (`PhotoCard`), reveal del resultado del check-in, celebración
  de racha.

## Voz y texto

- Segunda persona, frases cortas, sin jerga: «Cambiar» (no «Sustituir»),
  «Hidratos» (no «Hidr»), «Proteína» (no «Prot»).
- Nunca un número solo en una escala 1–5: siempre texto + barras.
- Los mensajes de error dicen qué hacer, no qué falló por dentro.

## Verificación

`mobile/src/constants/theme.test.ts` fija los valores de color, el cuerpo de
17 px, el botón de 56 px y el contraste AA. Cualquier cambio aquí actualiza el
test en el mismo commit.
