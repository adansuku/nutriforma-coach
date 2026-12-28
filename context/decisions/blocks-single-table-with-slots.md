# Bloques: una sola tabla `blocks` con `kind` y composición por `block_slots`

**Date**: 2026-12-17

## Decision
Los bloques reutilizables del entrenador (NUTRI-046) viven en una sola tabla
`blocks` con `kind` (`training_session`, `training_week`, `training_program`
y, para NUTRI-047, `meal`, `nutrition_day`, `nutrition_week`). Los bloques
hoja guardan sus ítems normalizados (`block_exercises`; `block_recipes`
llegará con la dieta). Los compuestos referencian otros bloques con
`block_slots(parent_block_id, child_block_id, day_offset, position)`: una
semana tiene sesiones en los días 0–6 y un programa tiene semanas (o
subprogramas) en desfases múltiplos de 7. La composición es **por
referencia**: editar una sesión cambia todas las semanas y programas que la
usan; borrar un bloque en uso se rechaza (FK `restrict` + 422 `in_use`).

## Discarded alternative
- **Una tabla por tipo** (`session_templates`, `week_templates`,
  `program_templates`): seis tablas casi iguales (nombre, deporte, etiquetas,
  estado, permisos, búsqueda) y una tabla de unión distinta por cada par
  padre-hijo.
- **Contenido embebido en JSON** (`blocks.content jsonb`): rápido de
  escribir, pero sin claves foráneas a `exercises` (un ejercicio borrado deja
  huecos), sin búsqueda «bloques que usan este ejercicio» y con la validación
  de métricas por deporte fuera de la base de datos.
- **Copiar las sesiones dentro de la semana** (composición por valor):
  cumpliría «sin repetir ejercicios a mano», pero un cambio en la sesión no
  llegaría a las semanas que la usan.

## Why
- Lo que ya fijaba la visión (`docs/11-plataforma-entrenador/vision.md`
  §Modelo de datos).
- Un solo modelo, una sola API, búsqueda y permisos (`LibraryItemPolicy`,
  celdas `edit_library`/`publish_library`) para todos los tipos.
- Un programa de 4 semanas a partir de 3 sesiones son 3 + 1 + 1 bloques y
  7 filas de `block_slots`, sin duplicar ningún `block_exercise`.

## Accepted cost
- La composición es un grafo: hay que impedir ciclos (un programa que se
  contiene a sí mismo) y limitar la profundidad (4 niveles) al guardar, y la
  expansión (`Blocks::Schedule`) carga un nivel por consulta.
- `kind` restringe qué columnas y filas tienen sentido (una sesión no tiene
  slots, una semana no tiene ejercicios): se valida en los modelos, no con
  restricciones de la BD.
- Aplicar un bloque al calendario (NUTRI-048) copia el contenido como
  instantánea; la referencia viva solo existe entre plantillas.
