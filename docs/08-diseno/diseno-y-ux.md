# Diseño y UX — Nutriforma

**Versión 1.0 — directrices de diseño y entregables visuales**
Documento interno · producto + diseño

El diseño es un **diferenciador del producto**, no un acabado final. Este documento fija los principios y lista los entregables visuales.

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

## Pendiente

- Construir el mockup de alta fidelidad (identidad visual: paleta, tipografía, tono de marca).
- Definir el sistema de diseño / tokens al arrancar la implementación de la app.
- Definir la plantilla de imágenes de catálogo (estilo, encuadre, paleta) — se materializa en el MVP 3 con la IA generativa.
