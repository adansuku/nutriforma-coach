# Calendario del cliente: registro de operaciones con instantánea para deshacer

**Date**: 2026-12-17

## Context
NUTRI-048 deja que un entrenador escriba en los planes de un cliente desde
su calendario: aplicar un bloque (hasta 364 días de golpe), copiar un rango,
mover una sesión o comida, reaplicar un bloque editado y pedir un borrador
al motor. El producto exige **deshacer** (un programa de 8 semanas mal
colocado no puede costar 8 semanas de borrar a mano) y **reaplicar** (traer
los cambios de un bloque sin perder lo demás). En modo `replace` una
operación **borra** sesiones y comidas que ya existían (del motor, de otra
operación o editadas a mano), así que deshacer tiene que devolverlas tal
cual. Lo que el cliente ya completó (`completions`, sin FK a la fila) nunca
se puede perder.

## Decision
- Tabla nueva `calendar_operations` (organización, cliente, quién, `kind`
  `apply|copy|move|reapply|engine_draft`, `mode`, bloque, rango de fechas,
  `undone_at`) con un `payload` jsonb que escribe un único sitio,
  `Calendar::Writer`:
  - `created`: ids de los planes, sesiones y comidas que creó;
  - `removed`: **copia completa** de cada fila que borró (con sus
    `session_exercises`), para restaurarla con su id y sus fechas;
  - `moved`: plan, día y posición de origen de cada fila movida;
  - `options`: lo que se pidió, para que un `reapply` lo repita.
- Las filas escritas llevan `calendar_operation_id` (FK `nullify`) además de
  `origin` y `source_block_id`.
- **Deshacer** es una pila por cliente: la última operación sin `undone_at`.
  `Calendar::Revert` borra lo creado (menos lo completado), restaura lo
  borrado con sus ids, devuelve lo movido y borra los planes creados que
  quedan vacíos. Las ediciones puntuales no son operaciones.
- Las operaciones de un cliente se serializan con un bloqueo de fila sobre
  su `coach_clients`; `dry_run` ejecuta todo dentro de un savepoint y lo
  deshace.

## Discarded alternative
- **Gema de versionado (`paper_trail` o similar)**: guarda cada cambio de
  cada fila, pero deshacer "la operación" obligaría a agrupar versiones de
  cuatro tablas por petición y revertirlas en orden; además versionaría
  también el motor y las ediciones puntuales, que no se quieren deshacer, y
  añade una dependencia y una tabla que crece con todo el tráfico de planes.
- **Borrado lógico + marcas de deshacer** (`deleted_at` en sesiones y
  comidas): deshacer sería quitar marcas, pero todas las lecturas del
  deportista, del motor, del check-in y de las completions tendrían que
  filtrar filas borradas, y las tablas acumularían basura de cada
  `replace`. Un olvido de filtro enseña al cliente sesiones que ya no tocan.
- **Recalcular el deshacer sin registro** (a partir de `origin` y
  `source_block_id`): sirve para borrar lo que puso un bloque, pero no sabe
  qué había antes en esas fechas (se perderían las filas reemplazadas), no
  distingue dos aplicaciones del mismo bloque, ni puede deshacer un `move` o
  un `copy`.

## Why
- Un solo registro por gesto del entrenador es exactamente la unidad que se
  deshace y se reaplica, y sirve de historial para la pantalla del
  calendario (NUTRI-053).
- Restaurar con el id original mantiene válidas las `completions`, las
  sustituciones y cualquier referencia de la app a esa fila.
- Las tablas de planes siguen sin estados nuevos: el deportista y el
  check-in leen igual que antes. El motor toma como «semana actual» el plan
  que va primero en la lista (por fecha, no `max(week)`) y nunca sobrescribe
  un plan con `origin` distinto de `engine` (`CoachPlanProtected`: el job lo
  salta, `/generate` → 409). Con `engine_plans: true` el calendario es de
  solo lectura (`engine_plans_enabled`), así que motor y entrenador no se
  pisan (provisional, revisión de NUTRI-048).
- Solo el último eslabón de una cadena de `reapply` es reaplicable: una
  operación con un `reapply` no deshecho ya no tiene filas propias.
- Todo es aditivo (tabla nueva y columnas nulas), sin dependencias.

## Accepted cost
- El `payload` puede ser grande: está acotado por los límites de la API (364
  días por aplicación; 28 días × 12 destinos al copiar).
- La instantánea depende de las columnas del momento: si se añaden columnas
  a `sessions`, `session_exercises` o `meals`, `Calendar::Snapshot` debe
  seguir restaurándolas (las que falten quedan con su default).
- Una fila restaurada cuyo plan o receta ya no existe no vuelve (se informa
  en `not_restored`); las ediciones hechas después de una operación se
  pierden al deshacerla.
- Solo se deshace en orden (pila), no una operación cualquiera del medio.
