# Arrastrar en el calendario del panel: drag and drop nativo, sin SortableJS

**Date**: 2026-12-17

## Context
El calendario del cliente en `/admin/panel` (NUTRI-053) permite arrastrar un
bloque guardado del panel lateral a un día y mover una sesión o comida a otro
día. La visión (`docs/11-plataforma-entrenador/vision.md`) proponía SortableJS
por importmap, y el ticket lo marca como opcional y siempre con alternativa de
botones.

## Decision
Drag and drop **nativo de HTML5** en un controlador Stimulus
(`calendar_dnd_controller.js`): las celdas de día son destinos de soltar; una
tarjeta soltada en otro día envía `move` (al final del día) y un bloque abre el
diálogo de aplicar con el bloque y la fecha. Cada gesto tiene su botón
(«Aplicar», «Mover a…», ↑/↓). *(Provisional.)*

## Discarded alternative
SortableJS por importmap: está pensado para reordenar listas, no para soltar
en celdas de una rejilla; añade una dependencia vendorizada que hay que
mantener y no aporta accesibilidad (los botones siguen haciendo falta). Se
puede añadir más adelante para reordenar dentro del día si hace falta.

## Consequences
- Sin dependencias nuevas de JS. En pantallas táctiles el arrastre nativo no
  funciona; allí se usan los botones.
- La interacción de arrastre no tiene specs de navegador hasta NUTRI-066
  (Playwright).
