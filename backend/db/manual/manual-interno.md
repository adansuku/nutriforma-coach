---
title: "El manual interno"
category: operations
position: 2
---

Este apartado, **Manuales**, explica al equipo qué hace cada parte. No lo ven entrenadores ni deportistas.

## Quién puede qué

- Cualquier persona del staff puede **leer, crear y editar**.
- Solo un **superadmin** puede **eliminar**.

## Entradas

Cada una tiene título, categoría, posición (orden dentro de la categoría) y contenido. No hay historial: al guardar se pierde la versión anterior.

## Entradas iniciales

- Se cargan con `db:seed`.
- La carga **nunca sobrescribe** una entrada existente: tus cambios se conservan.
- Si borras una entrada inicial, **volverá** en la siguiente carga.

## Cómo escribir (Markdown)

Se escribe en texto sencillo con marcas. Deja una línea en blanco antes de una lista.

    ## Subtítulo
    **negrita**
    - elemento de lista
    1. paso numerado
    [texto](https://ejemplo.com)

El HTML directo y los enlaces con código se eliminan.

## Cuándo actualizarlo

Cuando cambie una funcionalidad. Sé breve y no describas lo que aún no existe.
