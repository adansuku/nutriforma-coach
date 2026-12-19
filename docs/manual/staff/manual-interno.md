# Manual interno: qué hace cada parte

El apartado **Manuales** del panel guarda explicaciones cortas, para el equipo, de
qué hace cada parte de Nutriforma. Se leen y se escriben desde el propio panel. Solo
lo ve el staff: ni los entrenadores ni los deportistas.

## Quién puede hacer qué

| Acción | Staff | Superadmin |
|---|---|---|
| Leer, crear y editar entradas | Sí | Sí |
| Eliminar entradas | No | Sí |

## Cómo consultar una entrada

1. Pulsa **Manuales** en el menú. Las entradas salen agrupadas por categoría.

![Lista de entradas del manual interno](../img/staff-manual-desktop.png)

En el móvil se ve la misma lista:

![Lista del manual interno en el móvil](../img/staff-manual-mobile.png)

2. Pulsa el título de la que quieras leer. Debajo verás su categoría y la fecha de
   la última actualización. **← Manuales** vuelve a la lista.

![Una entrada del manual interno](../img/staff-manual-entrada-desktop.png)

## Cómo editar una entrada

1. Abre la entrada y pulsa **Editar**.
2. Cambia lo que necesites:
   - **Título**.
   - **Categoría**: se elige de una lista cerrada.
   - **Orden**: la posición dentro de su categoría (el número más bajo va primero).
   - **Contenido**: el texto.
3. Pulsa **Guardar cambios**. **Cancelar** sale sin guardar.

![Formulario de edición de una entrada](../img/staff-manual-editar-desktop.png)

No hay historial: al guardar se pierde la versión anterior.

## Cómo crear una entrada

1. En la lista, pulsa **Nueva entrada**.
2. Rellena **Título**, **Categoría**, **Orden** y **Contenido**.
3. Pulsa **Crear entrada**.

El título y el contenido son obligatorios.

## Cómo eliminar una entrada

Solo un superadmin ve el botón **Eliminar**.

1. Abre la entrada y pulsa **Eliminar**.
2. Confirma en el aviso del navegador.

## Cómo dar formato al texto

El contenido se escribe en texto sencillo con marcas (Markdown). Deja una línea en
blanco antes de una lista.

| Escribes | Obtienes |
|---|---|
| `## Título` | un subtítulo |
| `**palabra**` | texto en negrita |
| `- elemento` | una lista |
| `1. paso` | una lista numerada |
| `[texto](https://ejemplo.com)` | un enlace |

El HTML escrito a mano no se muestra.

## Entradas que ya vienen hechas

El manual trae una entrada por cada funcionalidad construida. Se cargan al preparar
los datos de la aplicación (`db:seed`, lo hace quien la instala o actualiza). Esa
carga **nunca sobrescribe** tus cambios, pero si eliminas una de esas entradas,
volverá a aparecer en la siguiente carga.

> Cuando cambie una funcionalidad, actualiza su entrada. Sé breve y no describas lo
> que todavía no existe.
