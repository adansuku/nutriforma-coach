# NUTRI-110: App — auditoría de diseño y usabilidad con capturas

- **Área:** mobile + docs · **Tipo de rama:** `docs`
- **Prioridad:** 🔴 alta · **Depende de:** NUTRI-072 (último ticket que toca pantallas de la app en esta ronda) y NUTRI-115 (demo multideporte)
- **Origen:** petición del propietario (2026-12-18): «actualizar la app mobile y darle estilo, diseño y usabilidad». Decisión: **pulir el sistema visual claro v2**, sin dirección visual nueva, y hacerlo al terminar la cola.

## Problema

El sistema visual claro (NUTRI-010) y los rediseños de Hoy, entreno, comida,
check-in, progreso, perfil y bienvenida (NUTRI-014…018) se hicieron con la app
de octubre. Desde entonces se han añadido muchas pantallas sin una pasada de
diseño de conjunto: mensajes, avisos y sus preferencias, «Tu entrenador»,
invitación por código, objetivo con fecha, editar perfil por secciones,
lesiones, horario de comidas, detalle de receta y de ejercicio, plan del
entrenador (omitir, valorar), racha y cumplimiento, aviso legal, RGPD, y las que
añadan 033, 034, 041 y 042. Cada una se hizo bien por separado; juntas no se
ha comprobado que la app se sienta un solo producto.

Este ticket **no cambia pantallas**: mide la distancia entre la app real y el
sistema de diseño y deja la lista de trabajo para NUTRI-111, 112 y 113.

## Alcance

### Dentro
- Regenerar todas las capturas `cliente-*` de `tools/screenshots/screens.json` a
  390 px con `tools/screenshots/run.sh`, añadiendo las pantallas de la app que
  falten (listar las rutas de `mobile/src/app/` y cruzarlas). Mirar cada
  captura (abrir las imágenes) y el código de la pantalla.
- Revisar cada pantalla contra `docs/08-diseno/diseno-y-ux.md` §Sistema visual
  claro (tokens, tipografía, componentes base, accesibilidad para todas las
  edades) y `docs/08-diseno/sistema-visual.md`:
  - **Estructura y navegación:** cómo se llega a cada pantalla, cuántos toques,
    si la pestaña correcta queda marcada, cabecera con «atrás», qué hay en Perfil
    y si mensajes, avisos y entrenador se encuentran sin buscar.
  - **Coherencia visual:** uso de los componentes de `mobile/src/components/ui/`
    frente a estilos sueltos, colores fuera de tokens, tamaños de texto,
    espaciados, radios, tarjetas, botones (primario, secundario, terciario),
    iconos con texto.
  - **Estados:** vacío, cargando, error, sin conexión, primer uso, listas largas.
  - **Usabilidad:** una decisión por pantalla en los flujos, lenguaje llano,
    objetivos táctiles ≥ 44–48 px, feedback al pulsar y al guardar, confirmación
    de acciones destructivas.
  - **Multideporte:** la app no da por hecho que el deportista corre. Revisar
    con un cliente de gimnasio, uno de pádel y uno de trail (demo de NUTRI-115)
    que cada uno ve sus métricas (series y peso, rondas, desnivel…) y que no
    aparecen kilómetros, ritmo o «carrera» en pantallas generales.
  - **Movimiento y accesibilidad:** microanimaciones (150–250 ms) y si respetan
    *Reduce Motion*, `accessibilityLabel`, orden de lectura, contraste, texto
    grande del sistema.
- Escribir `docs/08-diseno/auditoria-app-2026-12.md`:
  - una tabla por pantalla con cada hallazgo, captura, gravedad (🔴 🟠 🟡) y
    el ticket que lo resuelve: **111** (navegación y estructura), **112**
    (coherencia visual y estados) o **113** (movimiento, accesibilidad y
    feedback);
  - lo que falte en el sistema de diseño (componentes o tokens nuevos que
    piden las pantallas nuevas), como propuesta para 112.
- Si aparece un fallo funcional (no de diseño), anotarlo en la auditoría con
  «fuera de alcance» y, si es serio, crear su ticket con el siguiente ID libre.

### Fuera
- Cambiar código de pantallas (eso es 111–113).
- Una dirección visual nueva: el propietario eligió pulir la actual.
- El backoffice `/admin`.

## Criterios de aceptación
- Todas las rutas de `mobile/src/app/` tienen captura actual y aparecen en la
  auditoría (o una nota de por qué no).
- Cada hallazgo tiene captura, gravedad y ticket asignado (111, 112 o 113).
- `check-manual` en verde tras regenerar las capturas.
