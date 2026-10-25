# App light-only en MVP 1

**Date**: 2026-10-25

## Decision
La app renderiza siempre el tema claro: `useColors()` devuelve `Colors.light` y
`app.json` fija `userInterfaceStyle: "light"`. El mapa `Colors.dark` se conserva
con las mismas claves, pero nada lo consume.

## Discarded alternative
Claro por defecto + oscuro con los mismos tokens mapeados (opción (b) de
NUTRI-010). Se descarta para MVP 1 porque duplica la superficie de QA de cada
pantalla del rediseño (NUTRI-014…018) sin usuario que lo pida, y el doc de
diseño fija `background` siempre blanco.

## Why
La dirección v2 («muy limpia, clara y apta para todas las edades») es un
diferenciador del producto, y el coste real del modo oscuro no es el mapa de
colores: es revisar contraste, fotos, velos y estados en cada pantalla. Dejar
la estructura de tokens preparada permite añadirlo después como una decisión
de producto aislada, sin reescribir componentes.

## Accepted cost
Un usuario con el sistema en oscuro ve la app en claro. En web hay que forzar
el paleta en el hook (no basta `userInterfaceStyle`, que es nativo). Si algún
día se activa el oscuro, hay que decidir si `Colors.dark` sigue siendo válido o
se rehace contra los tokens v2.
