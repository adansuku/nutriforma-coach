# HZ-016: Notas privadas del equipo en la ficha del cliente

- **Área:** backend (backoffice)
- **Tipo:** UX
- **Valor:** 🟡 bajo · **Esfuerzo:** S

## Qué hace Harbiz

Cada cliente tiene «observaciones»: notas con título, tipo, fecha, autor y
visibilidad (solo yo o todo el equipo). El botón de notas está en todas las
secciones de la ficha (planificación, nutrición, evolución).

## Problema para el entrenador

Lo que el entrenador sabe del cliente («le molesta el hombro en press», «viaja
la semana que viene», «prefiere entrenar por la mañana») acaba en el móvil o
en la memoria, y el asistente o el compañero que lo cubre no lo ve.

## Propuesta para Nutriforma

- Notas por vínculo (`client_notes`: autor, texto, visibilidad
  `private | team`, fijada sí/no). Se ven en la ficha y en un panel lateral del
  calendario. Las fijadas salen arriba.
- Permisos: escriben el owner, el coach del cliente y sus asistentes; una nota
  privada solo la ve su autor. El cliente **nunca** las ve. Entran en la
  exportación de datos del cliente (GDPR, NUTRI-034) y se borran con el vínculo
  si él lo pide.
- Las notas también son contexto opcional para el resumen de HZ-006, solo si
  el entrenador lo activa.

## Alcance

### Dentro
- Modelo, policy, lista y alta en la ficha y en el calendario.

### Fuera
- Adjuntos.

## Criterios de aceptación
- Una nota «equipo» la ve el asistente asignado; una «privada», no.
- Ningún endpoint `/v1` del deportista devuelve notas.

## Relación con el backlog
- Ficha (NUTRI-073), equipo del cliente (NUTRI-101), GDPR (NUTRI-034).
