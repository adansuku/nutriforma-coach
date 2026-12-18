# HZ-010: Ajustar la plantilla al cliente al aplicarla (sin duplicarla)

- **Área:** backend (backoffice)
- **Tipo:** automatización
- **Valor:** 🟠 medio · **Esfuerzo:** M

## Qué hace Harbiz

Las plantillas de dieta vienen en **variantes fijas de calorías** (1700, 2000 y
2300 kcal) porque no se ajustan solas. En la cuenta revisada hay unos 50 planes
de dieta casi todos con el nombre de un cliente, y una agrupación con 7 planes
diarios («día 1» a «día 7») hechos para un solo cliente. Con los entrenos pasa
lo mismo: para adaptar uno a un cliente se duplica y se renombra.

## Problema para el entrenador

Por cada cliente se duplica y se edita la plantilla a mano (raciones,
ejercicios que no puede hacer). La librería se llena de copias casi iguales
que nadie mantiene.

## Propuesta para Nutriforma

Al **aplicar** un bloque desde el calendario (o desde HZ-002):

1. **Dieta, «Ajustar a sus kcal»** (activado por defecto si el cliente tiene
   objetivo): escala las raciones de la copia que se aplica al `target_kcal`
   del plan de nutrición que cubre esas fechas, con `Blocks::ScaleBlock` y sin
   crear un bloque nuevo en la biblioteca. La vista previa enseña las kcal antes
   y después.
2. **Entreno, «Adaptar a sus lesiones y material»**: propone sustituir los
   ejercicios que cargan una zona lesionada (regla R11) o que piden material
   que no tiene, con equivalentes de la biblioteca (mismo grupo muscular y
   patrón). Solo propone; el entrenador acepta o cambia cada sustitución en la
   vista previa.
3. **Sustituir en todo el plan:** en el calendario de un cliente, «Cambiar el
   ejercicio X por Y desde la fecha F» (o una receta), en todas las sesiones
   futuras no completadas, como una sola operación deshacible.

## Alcance

### Dentro
- Opción de escalar en `Calendar::ApplyBlock` (aditiva, en `apply_options`).
- Propuestas de sustitución por lesión y material en el `dry_run`.
- Operación «sustituir desde la fecha» en el calendario.

### Fuera
- Ajustar la plantilla original (sigue igual).
- Sustituciones elegidas por la IA (posible después con NUTRI-056).

## Criterios de aceptación
- Un día de dieta de 2000 kcal aplicado a un cliente con objetivo de 2400 queda
  en 2400 ± 2 % sin crear bloques nuevos.
- Un cliente con lesión de rodilla ve en la vista previa la propuesta de
  sustituir las sentadillas; si la acepta, se aplica ya sustituido.
- «Cambiar X por Y desde hoy» respeta lo completado y se deshace entero.

## Relación con el backlog
- Amplía NUTRI-047/052 (escalar), NUTRI-048/053 (aplicar) y NUTRI-002
  (R11). Lo usa HZ-002.
