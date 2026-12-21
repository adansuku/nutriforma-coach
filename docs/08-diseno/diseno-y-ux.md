# Diseño y UX — Nutriforma

**Versión 1.0 — directrices de diseño y entregables visuales**
Documento interno · producto + diseño

El diseño es un **diferenciador del producto**, no un acabado final. Este documento fija los principios y lista los entregables visuales.

> **Detalle operativo.** Los valores exactos (color, tipografía, radios, espaciado y componentes) están en [`sistema-visual.md`](sistema-visual.md); la composición de cada pantalla, en [`canvas.md`](canvas.md); las fotos, su licencia y el fallback, en [`imagenes.md`](imagenes.md). Este documento manda en principios; esos tres, en ejecución.
>
> **Tema oscuro.** El MVP 1 se entrega solo en claro (`context/decisions/light-only-theme-mvp1.md`). La estructura de tokens deja el oscuro como un mapeo posterior, no como un rediseño.

## Principios de diseño

- **Moderno y sencillo.** Estética actual, limpia, sin recargar. Menos opciones visibles, mejor jerarquía.
- **UX por encima de todo.** El usuario ejecuta un plan a diario (check-in, plan del día): cada pantalla debe ser rápida, clara y con la mínima fricción. El check-in en ~1 minuto es un requisito de diseño, no una aspiración.
- **Animación con propósito.** Microanimaciones donde aportan: transiciones entre pantallas, feedback de acciones (marcar hecho, enviar check-in), reveals de contenido, celebración de logros (rachas, objetivos de microbiota). Nunca decorativas ni intrusivas. Respetar siempre `prefers-reduced-motion`.
- **Consistencia.** Un sistema de diseño (tokens de color, tipografía, espaciado, componentes) compartido entre pantallas y, cuando aplique, entre la app (Expo/React Native) y la web.
- **Accesibilidad.** Contraste legible, foco visible, objetivos táctiles amplios, soporte de tema claro/oscuro.

## Entregables visuales

| Entregable | Fidelidad | Para qué | Estado |
|---|---|---|---|
| **Wireframes** | Baja (gris, sin marca) | Validar estructura y flujo de las pantallas clave con el equipo/socio | Hecho (onboarding, plan diario, check-in, progreso) |
| **Mockup vendible** | Alta (identidad visual, animado) | Material de venta para inversores y early adopters; demostrar el producto | Pendiente |
| **Sistema de diseño** | — | Tokens y componentes reutilizables para implementar | Pendiente (al empezar la app) |
| **Plantilla de imágenes de catálogo** | Alta | Look & feel único para las imágenes IA de recetas/ejercicios | Pendiente (MVP 3) |

> Los wireframes de baja fidelidad son la herramienta de validación interna; **no** representan el diseño final. El mockup de alta fidelidad es el material que se enseña fuera.

## Imágenes de catálogo (plantilla de marca)

Cada receta y cada ejercicio del catálogo llevan una **imagen con look & feel consistente**, generada por IA (MVP 3) a partir de una **plantilla de marca** para que todo el catálogo se vea como un sistema, no como imágenes sueltas de internet.

La plantilla fija los elementos comunes:

- **Estilo visual** — mismo tratamiento para todas (p. ej. fotografía cenital para platos; ilustración limpia sobre fondo neutro para ejercicios). A definir con la identidad de marca.
- **Encuadre y composición** — mismo ángulo, márgenes y proporción (relación de aspecto única para toda la app).
- **Paleta y fondo** — fondo y acentos coherentes con la marca.
- **Post-proceso opcional** — marco/overlay al guardar (Active Storage) para reforzar la coherencia.

Implementación (MVP 3): *prompt base de marca* fijo + parámetros por ítem (nombre, tipo, ingredientes). La API de Claude no genera imágenes; se usará un modelo de texto-a-imagen (proveedor a decidir). Las imágenes entran como `borrador` y se revisan antes de publicar, igual que el resto del contenido IA. Campo `imagen_url` en `RECETA`/`EJERCICIO`.

## Pantallas clave del MVP 1

1. **Onboarding / formulario inicial** — recoge `PERFIL` + `LESION` por pasos; input del motor de reglas.
2. **Plan diario** — dieta + entreno de hoy, con sustituciones y etiquetas de microbiota.
3. **Check-in semanal** — 6 campos (2 pre-rellenados) + bloque opcional con señales digestivas; dispara el motor de ajuste.
4. **Progreso** — tendencia de peso, adherencia, rendimiento y métricas de microbiota.

## Sistema visual claro (v2 · octubre 2026)

Dirección aprobada para la app y el backoffice: **muy limpia, clara y apta para
todas las edades**, con aire deportivo. Sustituye al look oscuro/denso actual.

**Referencia visual:** canvas *Nutriforma — Rediseño claro* (privado, del
propietario del repo): https://claude.ai/artifact/95vuqZEe7EibRUvV6QyRp5 —
artboards Bienvenida, Deporte, Hoy, Entreno, Comida, Check-in, Progreso y
Backoffice · Inicio. Los valores de abajo son la fuente de verdad; el canvas
es la referencia de composición.

### Tokens

| Token | Valor | Uso |
|---|---|---|
| `background` | `#ffffff` | Fondo de pantalla (siempre blanco) |
| `surface` | `#f4f6f5` | Tarjetas, campos, botón terciario — sin borde ni sombra |
| `border` | `#e8ece9` | Solo separadores (tab bar, menú lateral) |
| `track` | `#e1e7e3` | Fondo de barras y anillos de progreso |
| `ink` | `#121a16` | Texto principal, botón secundario |
| `inkMuted` | `#4a5650` | Texto secundario (≥ 4.5:1 sobre blanco y `surface`) |
| `green` | `#18c26a` | **Único color de acción**: botón primario, progreso, selección. Texto encima: `#0c1a12` |
| `greenText` | `#087a3e` | Enlaces y texto verde sobre blanco |
| `greenSoft` | `#eaf8f0` / `#dff5e8` | Fondos de selección, chip activo del tab bar |
| `draft` | `#fff6ea` / `#fdecd6` / `#8a4a06` | Borrador IA / pendiente de revisión (fondo / chip / texto) |

Sin degradados decorativos (solo un velo oscuro bajo texto sobre foto), sin
sombras salvo la barra flotante, sin emoji como iconos.

### Tipografía

- **Barlow Condensed 700** — títulos (26–40 px) y cifras grandes (30–72 px). Frase normal, no mayúsculas.
- **Barlow 400–700** — cuerpo **17 px** por defecto; secundario mínimo 15 px; etiquetas del tab bar 14 px.

### Accesibilidad para todas las edades (requisito, no extra)

- Botón primario 56–60 px de alto en píldora; cualquier objetivo táctil ≥ 44–48 px.
- Iconos (SVG trazo 2 px) **siempre con texto**; nada solo-icono sin `accessibilityLabel`.
- Lenguaje llano: "Cambiar" (no "Sustituir"), "Hidratos" (no "Hidr"), preguntas en segunda persona.
- Una decisión por pantalla en flujos (check-in, onboarding): pregunta grande, opciones grandes, barra de pasos.
- Escalas 1–5 con texto + barras de nivel, nunca números solos.
- Microanimaciones 150–250 ms, siempre respetando `prefers-reduced-motion` / *Reduce Motion*.

### Componentes base

Botón (primario verde / secundario tinta / terciario `surface`), tarjeta con
foto + chip, anillo de progreso, barra de progreso, chip, opción de escala con
barras, barra de pasos, cabecera con botón atrás, tab bar de 4 (Hoy · Check-in
· Progreso · Perfil) con etiqueta e indicador en píldora `greenSoft`.

Desde NUTRI-112 el sistema incluye también los componentes de estado (`ErrorState`,
`EmptyState`, `Skeleton*`, `InlineNotice`), de ajustes (`SettingsSection`,
`SettingRow`), de confirmación (`ConfirmBlock`) y otros (`Tag`, `Checkbox`,
`MetricTile`, `IconButton`, `EffortScale`, `MessageBubble`, `BrandMark`), y los
tokens `Spacing.screen`, `Type.step`, `Type.badge`, `AuthMaxWidth`, `missed`,
`dangerText` y `dangerSoft`. Valores y patrón de estados (cargando, vacío, error,
sin conexión) en [`sistema-visual.md`](sistema-visual.md) §Componentes de estado.

## Auditoría de la app (diciembre 2026)

[`auditoria-app-2026-12.md`](auditoria-app-2026-12.md) (NUTRI-110) mide la app
contra este sistema pantalla por pantalla, con capturas, gravedad y el ticket
que resuelve cada hallazgo: NUTRI-111 (navegación), NUTRI-112 (coherencia
visual y estados) y NUTRI-113 (movimiento, accesibilidad y feedback). Su sección
«Lo que falta en el sistema de diseño» es la propuesta de componentes y tokens
nuevos para NUTRI-112.

## Pendiente

- Implementar el sistema visual claro en la app y el backoffice (tickets NUTRI-010, 011, 014…018 y 020).
- Valorar si se mantiene un tema oscuro como opción secundaria (se decide en NUTRI-010).
- Definir la plantilla de imágenes de catálogo (estilo, encuadre, paleta) — se materializa en el MVP 3 con la IA generativa.
