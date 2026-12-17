# Calendario del plan en el backend, con la zona horaria por cabecera `X-Time-Zone`

**Date**: 2026-12-17

## Decision
El backend traduce fecha ↔ día del plan en un único sitio, el PORO puro
`Rules::PlanCalendar` (NUTRI-023): el día N es `starts_on + (N - 1)` y el plan
cubre `starts_on..starts_on + 6`. Los serializers de planes devuelven
`ends_on`, `today_day` (1–7 o `null`), `period` (`upcoming` | `current` |
`finished`), `days` (7 entradas; en entreno, descanso explícito con
`rest: true`) y la `date` de cada sesión y comida. Fuera de la semana del plan
no hay "hoy": no se envuelve con `% 7`, un plan caducado es `finished`.

"Hoy" se resuelve en la zona IANA que envía la app en la cabecera
`X-Time-Zone` (la del dispositivo). `V1::BaseController` la aplica con
`Time.use_zone` alrededor de cada acción; ausente o desconocida, se usa la
zona de la app (`Madrid`), nunca un error. La misma zona fija el `starts_on`
de un plan al generarlo. La app solo pinta lo que devuelve la API; se borra
`planDayIndex` del cliente.

## Discarded alternative
- **Seguir calculándolo en mobile** (`plan-day-computed-in-mobile`): lógica
  duplicada, dependiente del reloj del móvil y con `% 7`, que enseñaba días
  de una semana ya terminada.
- **Zona horaria como columna del perfil** (`profiles.time_zone`): exige
  migración, una pantalla para elegirla y mantenerla al día; al viajar, el
  "hoy" del plan no seguiría al dispositivo.

## Why
La regla del calendario vive junto al generador (que fija `starts_on`) y se
prueba aislada con fechas fijas. La cabecera sigue al dispositivo sin pedir
nada al usuario ni tocar el esquema, y un cliente con una zona rara sigue
recibiendo su plan.

## Accepted cost
- Cada cliente de la API tiene que enviar la cabecera; sin ella, "hoy" es el
  de Madrid. Los jobs heredan la zona de la petición que los encola
  (ActiveJob la serializa y ejecuta el job con `Time.use_zone`); los que no
  nacen de una petición usan la de la app.
- El mismo plan puede dar un `today_day` distinto según el dispositivo que
  pregunte (dos zonas con días distintos alrededor de medianoche).
- La respuesta del plan depende del día en que se pide: no se puede cachear
  entre días.

> Supersedes: plan-day-computed-in-mobile.md
