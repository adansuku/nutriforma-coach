# NUTRI-101: Ficha del cliente — asignar asistentes y cambiar de entrenador

## Story
Como propietaria de un centro, quiero asignar asistentes a un cliente y pasarlo a otro entrenador desde su ficha web, para que el rol asistente sirva de algo y pueda repartir el trabajo.

## Goal
El bloque «Equipo» de la ficha (`/admin/panel/clients/:id`) muestra y gestiona entrenador y asistentes; «Invitar cliente» deja al propietario elegir el entrenador.

## Context
El modelo y la API lo soportan desde NUTRI-044 (`coach_client_assistants`, `ManageCoachClient`, `CoachClientPolicy#reassign?`/`#manage_assistants?`), pero desde NUTRI-074 la web es la única interfaz y no lo expone.

## Scope
### In scope
- Bloque «Equipo» en la ficha de un cliente **activo**: entrenador + asistentes.
  - `reassign?` (propietario / soporte): selector de entrenador (miembros `owner`/`coach`).
  - `manage_assistants?` (propietario todos, entrenador los suyos): añadir (selector de asistentes de la org no asignados) y quitar.
  - Sin permiso (asistente): solo lectura.
- Rutas nuevas (sin lógica de negocio en el controlador, todo en `ManageCoachClient`):
  - `PATCH /admin/panel/clients/:client_id/coach` → `ClientCoachesController#update` (`client[coach_id]`), `authorize :reassign?`.
  - `POST /admin/panel/clients/:client_id/assistants` (`user_id`) → `ClientAssistantsController#create`, `authorize :manage_assistants?`.
  - `DELETE /admin/panel/clients/:client_id/assistants/:id` (id = user id) → `#destroy`, `authorize :manage_assistants?`.
- «Invitar cliente»: el selector de entrenador aparece en modo soporte (como hoy) o si `invite_for_another_coach?` y la org tiene >1 miembro `owner`/`coach`; por defecto el usuario actual. Un `coach_id` ajeno sin ese permiso → 403 (como la API).
- Asistente: Inicio sin la tarjeta «Invitaciones pendientes» ni el botón «Ir a clientes» del estado vacío; Clientes sin botones que lleven a otra pantalla vacía.
- i18n `es`, request specs, manual + capturas.

### Out of scope
- Reparto masivo, filtro por entrenador, avisos (NUTRI-059). Cambios en API o esquema.

## Closed decisions
- Bloque solo en clientes activos (ticket). Invitado/archivado: sin bloque.
- Rutas anidadas en el cliente con controladores propios (REST), no acciones extra en `ClientsController`.
- Cambio de entrenador con `turbo_confirm`; añadir/quitar asistente sin confirmación (reversible).
- Si la org no tiene asistentes: texto vacío con enlace a Ajustes (solo si puede gestionar miembros).
- Tras cada acción: redirect 303 a la ficha con aviso flash; error 422 de `ManageCoachClient` → la ficha con `@action_error` (como `archive`).
- Auditoría: `audit_resource(coach_client)` en cada acción, como `archive`.

## Expected behavior
- Normal: la propietaria añade a Diego → Diego ve el cliente en Inicio y Clientes, ficha sin acciones (solo lectura).
- Normal: la propietaria cambia el entrenador → la ficha muestra el nuevo.
- Edge: entrenador (no propietario) no ve el selector de entrenador; `PATCH .../coach` → 403.
- Edge: asistente `POST .../assistants` con su propio id sobre un cliente asignado → 403; sobre uno no asignado → 404.
- Edge: `user_id` que no es asistente de la org / `coach_id` que no es coach → 422 con mensaje i18n existente.
- Edge: cliente de otra org → 404. Cliente archivado → 422 (`archived`).

## Success criteria
- Criterios de aceptación del ticket cubiertos por request specs.
- RSpec, RuboCop, Brakeman en verde; manual actualizado.

## Architectural impact
- Affected services: backend (backoffice panel).
- Referenced decisions: NUTRI-044 (CoachClientPolicy), NUTRI-073 (panel web).
- Requires a new decision?: no

## Risks
- Selector de entrenador expuesto a quien no debe: la vista usa la policy y el controlador vuelve a autorizar.
