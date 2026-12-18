# NUTRI-112: App — coherencia visual y estados de todas las pantallas

- **Área:** mobile · **Tipo de rama:** `feat`
- **Prioridad:** 🔴 alta · **Depende de:** NUTRI-111
- **Origen:** petición del propietario (2026-12-18): pasada de diseño y usabilidad de la app, puliendo el sistema visual claro v2.

## Problema

Las pantallas añadidas desde octubre usan a veces estilos sueltos en vez de los
componentes de `mobile/src/components/ui/` y los tokens de
`docs/08-diseno/diseno-y-ux.md` §Sistema visual claro. También faltan estados
vacío, de carga y de error cuidados en varias de ellas.

## Alcance

### Dentro
- Resolver los hallazgos de **coherencia visual y estados** de
  `docs/08-diseno/auditoria-app-2026-12.md` (NUTRI-110), pantalla por pantalla.
- Toda pantalla usa los componentes base y los tokens: botones (primario,
  secundario, terciario), tarjetas, chips, cabecera, campos, escalas. Nada de
  colores, tamaños o radios fuera de los tokens.
- Añadir al sistema los componentes que la auditoría eche en falta (por ejemplo
  estado vacío, lista con secciones, fila de ajuste, burbuja de mensaje,
  esqueleto de carga, aviso en línea), con su test, y usarlos en todas las
  pantallas donde apliquen. Actualizar `docs/08-diseno/` con los componentes
  nuevos.
- Estados en cada pantalla con datos: **cargando** (esqueleto, no pantalla en
  blanco), **vacío** (texto que explica qué hacer y, si aplica, un botón),
  **error** (mensaje claro y reintentar) y **sin conexión**.
- Jerarquía tipográfica y espaciado coherentes; imágenes de recetas y
  ejercicios con la misma proporción y un sustituto si faltan.
- Capturas regeneradas y manual del cliente al día.

### Fuera
- Una dirección visual nueva o un tema oscuro.
- Navegación (NUTRI-111) y animaciones (NUTRI-113).

## Criterios de aceptación
- Ninguna pantalla de `mobile/src/app/` usa colores hexadecimales o tamaños
  sueltos fuera de los tokens (comprobable con una búsqueda en el diff).
- Toda pantalla con datos tiene estado de carga, vacío y error, con capturas.
- Los hallazgos 🔴 y 🟠 de la auditoría asignados a 112 están resueltos; los 🟡
  que queden, anotados en la auditoría.
- Typecheck, lint, Jest y export web en verde; textos vía i18n (`es`).
