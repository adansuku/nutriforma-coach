# Modo soporte del staff: un `SupportActor` con rol `owner`, autor nulo y auditoría en `support_events`

**Date**: 2026-12-17

## Decision
Cuando el staff (`Admin`) abre el panel de una organización en **modo soporte**
(NUTRI-075), el panel actúa con un **`SupportActor`**: un PORO
(`Data.define(:admin, :organization)`, `backend/app/models/support_actor.rb`)
que nunca se guarda. Tiene `id` nil, `support?` true y responde
`role_in(organization)` → `"owner"` solo para esa organización
(`SupportActor::ROLE`, provisional) y `organization_roles` → `[[org_id, "owner"]]`.
`User` gana la misma interfaz (`role_in`, `organization_roles`, `support?` false),
y `OrganizationScopedPolicy` y los scopes preguntan con ella. Así la matriz de
permisos (`permission-matrix-single-poro.md`) se aplica sin cambios.

En los controladores del panel, `panel_actor` (el coach o el `SupportActor`) va a
Pundit y a los query objects, y `panel_author` (el coach o **nil**) es lo que se
escribe como `created_by` / `invited_by`. Lo que crea el staff queda **sin
autor**, y quién fue lo guarda la tabla **`support_events`** (admin, organización,
acción `enter`/`exit`/`create`/`update`/`destroy`, recurso, `controller#action`),
que escribe un `after_action` en cada escritura correcta. Para permitirlo,
`invitations.invited_by_id` pasa a admitir nulo (migración reversible, sin
tocar datos).

## Discarded alternatives
- **Un `User` falso o una membresía real** del staff en la organización. Las
  policies funcionarían sin tocarlas, pero ensucia los datos del cliente: el
  staff saldría en **Ajustes** como miembro, contaría como owner (la regla «al
  menos un owner»), recibiría clientes y habría que limpiar al salir.
- **Suplantar a un `User` concreto** (entrar como el owner). Es lo más fiel a lo
  que ve el entrenador, pero lo que haga el staff quedaría a nombre de esa
  persona, sin rastro de quién fue. El ticket lo deja fuera.
- **Columnas `created_by_admin_id`** (aditivas, nullable) en cada tabla con
  autor (`exercises`, `recipes`, `foods`, `blocks`, `invitations`,
  `coach_clients`…). Da la autoría en la propia fila,
  pero son muchas migraciones, cada servicio tiene que rellenarlas y cada
  policy decidir qué significa «creado por el staff».

## Why
- Ningún dato del cliente cambia de forma: no hay filas nuevas en
  `memberships` ni en `users`, y la autoría nula ya existía (cuenta borrada →
  `on_delete: nullify`), con su regla: un ítem sin creador solo lo publica o
  borra un owner.
- Una sola tabla de auditoría cubre entrar, salir y todas las escrituras, con
  quién y sobre qué, y la ficha de la organización la enseña.
- El `after_action` en `Panel::BaseController` cubre las pantallas nuevas sin que
  cada controlador se acuerde de auditar (solo nombran el recurso creado con
  `audit_resource`).

## Accepted cost
- Lo que crea el staff no se puede atribuir mirando la fila: hay que cruzarla con
  `support_events` (`resource_type` + `resource_id`). Un coach no puede publicar
  ni borrar lo que creó el staff; un owner sí.
- Lo personal no tiene sentido sin `User`: favoritos y su filtro se ocultan
  (el endpoint responde 403), el selector de organización también, y al invitar
  un cliente el staff elige el entrenador (por defecto el owner más antiguo).
- Todo código del panel que use `current_coach` en vez de
  `panel_actor`/`panel_author` es un bug en modo soporte: hay que cubrir cada
  pantalla con un spec en ese modo.
- Los permisos son los del owner, sin niveles (soporte de solo lectura): si hace
  falta, se cambia `SupportActor::ROLE` o se añade un rol a la matriz.
