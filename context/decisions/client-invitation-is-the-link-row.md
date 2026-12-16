# La invitación de cliente es la propia fila `coach_clients`

**Date**: 2026-12-16

## Decision
Una invitación de cliente es una fila de `coach_clients` en estado `invited`
(con `code` de 8 caracteres, `email` opcional y `expires_at`); al aceptarla, la
misma fila pasa a `active` con `client_id`. No se usa la tabla `invitations`
de NUTRI-043, que queda solo para miembros (`coach`/`assistant`).

## Discarded alternative
Reutilizar `invitations` con `role: client` y un código corto, como sugería la
visión. Habría obligado a filtrar el rol `client` en todos los flujos de
miembros (`AcceptInvitation`, el listado del owner, el registro con
`invitation_token`): un olvido convierte a un cliente en miembro de la
organización. Además, la invitación de miembro exige email y un token largo.

## Why
- El ciclo de vida del vínculo ya incluye `invited` (lo pide el ticket): la
  lista de clientes del entrenador muestra las invitaciones abiertas sin
  unir dos tablas.
- Las reglas de alcance (entrenador propio, asistentes asignados, reasignar)
  se aplican igual a la invitación y al cliente activo.

## Accepted cost
- `client_id` es nullable mientras la fila está `invited`, y `code` queda en
  la fila como histórico tras aceptarla (el serializer solo lo expone en
  `invited`).
- Dos mecanismos de invitación con reglas parecidas (caducidad 7 días, email
  sin mayúsculas) que hay que mantener alineados.
