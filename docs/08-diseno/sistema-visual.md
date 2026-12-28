# Sistema visual — valores exactos

**Versión 2.2 — 2026-12-21 (NUTRI-112).** Complementa `diseno-y-ux.md §Sistema visual claro`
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
| `dangerText` | `#b42323` | Texto e icono de peligro sobre `surface` (contraste AA) |
| `dangerSoft` | `#fdecec` | Fondo del aviso de peligro (`InlineNotice` tono `danger`) |
| `missed` | `#9a7b5b` | Lo no cumplido (sesión o comida omitida): marrón cálido apagado, nunca rojo (`Brand.missed` para SVG) |
| `control` | `#76837c` | Borde de un control sin relleno: anillo de un check pendiente, pista apagada del interruptor (4,0:1 sobre blanco, 3,6:1 sobre `surface`) |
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
| `step` | 17 / 26 | Barlow 500 (instrucciones numeradas: técnica, preparación) |
| `badge` | 14 / 18 | Barlow 700 (solo el número de un contador) |
| `label` | 14 / 18 | Barlow 600 |

Reglas duras:
- Cuerpo **17 px**; secundario **15 px** mínimo. Los **14 px** están reservados
  a las etiquetas del tab bar (y al número de un contador, `Type.badge`).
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
Márgenes de pantalla **20** (`Spacing.screen`, en todas las pantallas; `Spacing.half` = 2
solo para ajustes de un píxel); separación entre bloques **16**; padding de tarjeta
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
| Ancho máximo | 560 (`AppMaxWidth`), centrado, también en Mensajes y Tu entrenador y en las hojas modales; 460 (`AuthMaxWidth`) en bienvenida, acceso, recuperar y nueva contraseña y «no encontrada» |

## Componentes de estado, ajustes y confirmación (NUTRI-112)

Todos en `mobile/src/components/ui/`. Ninguna pantalla repinta lo que ya hacen.

| Componente | Para qué |
|---|---|
| `ErrorState` | Fallo al cargar. Texto según el tipo de error (`offline`, `timeout`, `server`) y botón «Reintentar» solo si hay `onRetry`. Anuncia el error al lector de pantalla |
| `EmptyState` | Nada que mostrar: título, explicación, icono y, si procede, un botón |
| `Skeleton`, `SkeletonBlock`, `SkeletonCard`, `SkeletonList`, `SkeletonMetric` | Esqueleto de carga con la forma de lo que viene. Anuncia «Cargando…» y no se mueve con *Reduce Motion* |
| `InlineNotice` | Aviso dentro de la pantalla, tonos `success`, `info` y `danger` |
| `Tag` | Etiqueta informativa que no se pulsa (`neutral` o `green`). `Chip` es solo para lo pulsable |
| `Checkbox` | Casilla con texto |
| `MetricTile` y `MetricRow` | Cifra con su etiqueta; `MetricRow` las reparte y las baja de línea si no caben |
| `SettingsSection` y `SettingRow` | Sección de ajustes con fila de 56 px como mínimo; admite icono, detalle, interruptor (`trailing`) y variante `danger` |
| `ConfirmBlock` | Confirmación de una acción destructiva: título, mensaje, botón `danger` y «Cancelar» terciario. Es la única forma de confirmar un borrado |
| `IconButton` | Botón de icono con etiqueta accesible y contador opcional (`count`) |
| `EffortScale` | Escala de esfuerzo del 1 al 5 con palabra, para valorar una sesión |
| `MessageBubble` | Burbuja de mensaje con autor y hora; la propia a la derecha |
| `BrandMark` | La «N» de marca, una sola en toda la app (`size`, 56 por defecto) |
| `Button` `danger` | Solo dentro de `ConfirmBlock`. Las entradas a una acción destructiva son `SettingRow variant="danger"` o `TextButton tone="danger"` |
| `TextButton` `align` | Alineación a la izquierda o centrada, para que no quede centrado entre textos a la izquierda |

### Patrón de estados de una pantalla con datos

`useResource` (`mobile/src/hooks/use-resource.ts`) devuelve `loading`, `ready` o
`error` (con el tipo de error). Toda pantalla con datos sigue el mismo orden:

1. `loading`: esqueleto con la forma del contenido, nunca pantalla en blanco.
2. `error`: `ErrorState` con el tipo (`offline`, `timeout`, `server`) y
   «Reintentar». **Nunca** se ofrece «Generar» ni «Crear» ante un error: un fallo
   de red no significa que no haya datos.
3. `ready` sin datos: `EmptyState` que explica qué hacer y, si procede, un botón.
4. `ready`: el contenido. Si una recarga en segundo plano falla, se conservan los
   datos que ya había. Si cambian las dependencias (otro plan, otro día, otro
   rango), se vuelve a `loading`: las rutas que siguen montadas nunca enseñan los
   datos de la clave anterior.

Las acciones que fallan (guardar, marcar) enseñan su error junto al botón con
`errorMessage`. Cada petición tiene un límite de 20 s (`REQUEST_TIMEOUT_MS`).

Objetivo táctil mínimo **48×48**. Iconos siempre con texto o
`accessibilityLabel`.

### Componentes de movimiento y accesibilidad (NUTRI-113)

| Componente | Especificación |
|---|---|
| `Sheet` | Hoja inferior común (Cambiar, Registrar medida): velo `overlay`, panel con `sheet`, sin animación con *Reduce Motion* |
| `NumberStepper` | Valor con botones −/+ de 48 px; se puede escribir el valor (peso del check-in) |
| `SwitchControl` | Interruptor con pista apagada `control` y bola de marca; `SettingRow` con `checked` hace pulsable la fila entera |
| `OptionChip` | Chip de opción de 48 px de alto, con rol y estado `selected` |
| `PasswordField` | Campo de contraseña con «Mostrar» / «Ocultar» |
| Foco en web | Anillo `FocusRing` (2 px, desfase 2) solo con teclado (`:focus-visible`) |

Reglas de accesibilidad: objetivos táctiles de al menos 48 px; las acciones
repetidas llevan el nombre del elemento en la etiqueta («Cambiar Sentadilla»); las
preguntas de cada paso son encabezados y el foco salta a la pregunta del paso nuevo.

## Movimiento

- Tokens `Motion`: `fast` 150 ms, `base` 220 ms, `slow` 250 ms, siempre
  `ease-out`. Nada decorativo.
- Todo pasa por `useMotion` (`hooks/use-motion.ts`): con *Reduce Motion* la
  duración es 0 y no se anima nada (ni desplazamientos ni opacidad). Presets de
  entrada: `fade`, `slideUp` (desplazamiento de 8 px), `pop` (escala desde 0,85) y
  `sheet` (la hoja sube desde el borde).
- Respuesta al pulsar: `Pressed` opacidad 0,7; `Disabled` opacidad 0,4 (un botón
  desactivado se ve claramente más apagado que uno pulsado).
- Háptica (`expo-haptics`): ligera al marcar algo como hecho, de éxito al completar
  el día. Nunca en web.
- Transición de pestañas: fundido.
- Animaciones permitidas: transición entre pantallas y pestañas, feedback al
  marcar hecho, entrada de foto (`PhotoCard`), reveal del resultado del check-in,
  celebración de día completado y de racha.

## Voz y texto

- Segunda persona, frases cortas, sin jerga: «Cambiar» (no «Sustituir»),
  «Hidratos» (no «Hidr»), «Proteína» (no «Prot»).
- Nunca un número solo en una escala 1–5: siempre texto + barras.
- Los mensajes de error dicen qué hacer, no qué falló por dentro.

## Verificación

`mobile/src/constants/theme.test.ts` fija los valores de color, el cuerpo de
17 px, el botón de 56 px y el contraste AA. Cualquier cambio aquí actualiza el
test en el mismo commit.
