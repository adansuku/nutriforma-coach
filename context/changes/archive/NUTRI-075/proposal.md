# NUTRI-075: El staff abre el panel de cualquier organización (modo soporte)

## Story
Como staff de Nutriforma (`Admin`), quiero abrir el panel `/admin/panel` de cualquier organización con los permisos de su owner, para ver lo que ve el entrenador y ayudarle.

## Goal
Desde Organizaciones (lista y ficha) → «Abrir panel» → panel de esa organización en **modo soporte**, con barra fija que lo avisa, cada escritura auditada y «Salir» de vuelta a la ficha.

## Context
Tras NUTRI-073 un `Admin` en `/admin/panel` vuelve a `/admin`. La visión ya da al staff «soporte, todas las organizaciones».

## Scope
### In scope
- Entrar `POST /admin/organizations/:id/support` (staff) y salir `DELETE /admin/panel/support`.
- Modo soporte en la sesión del `Admin` (`session[:support_organization_id]`); solo si hay `Admin` autenticado.
- `SupportActor` (PORO, `Data.define(:admin, :organization)`): `id` nil, `support?` true, rol `owner` solo en esa organización. Las policies piden el rol con `user.role_in(organization)` y los scopes con `user.organization_roles` (también en `User`). Sin membresía ni `User` en la BD.
- Autoría nula + auditoría: lo creado por el staff queda con `created_by_id`/`invited_by_id` nulos y el evento guarda admin y recurso. `invitations.invited_by_id` pasa a admitir nulo (migración reversible, sin tocar datos).
- Tabla `support_events` (aditiva): `admin_id`, `organization_id`, `action` (`enter exit create update destroy`), `resource_type`, `resource_id`, `detail` (`controller#action`), `created_at`.
- Barra de soporte fija arriba en todas las pantallas del panel (también móvil) con «Salir».
- Ficha de la organización: botón «Abrir panel» y últimos 20 eventos; lista: acceso directo por fila.
- Manual del staff (`docs/manual/staff/`) con capítulo y capturas.
### Out of scope
- Suplantar un `User` o entrar como deportista; niveles de permiso del staff; calendario del panel (aún «Próximamente», NUTRI-053).

## Closed decisions
- Permisos = `owner` de esa organización (`SupportActor::ROLE`, provisional). Otra organización → 404 igual que hoy.
- Autoría: **autor nulo + evento** (sin columnas `created_by_admin_id`). Consecuencia: lo creado por el staff solo lo publica/borra un owner (regla de «sin creador»).
- Invitar cliente en soporte: el staff no puede ser el entrenador → selector de entrenador (owner/coach) con la owner más antigua por defecto; `InviteClient` acepta `invited_by: nil` + `inviter_role:`.
- Favoritos y filtro «Míos»: son de una persona → ocultos en soporte; el endpoint de favorito responde 403.
- Selector de organización oculto en soporte; `PATCH /admin/panel/organization` en soporte vuelve al inicio sin cambiar nada.
- Auditoría: `after_action` en `Panel::BaseController` para métodos no GET con respuesta < 400; acción por nombre (`create`/`duplicate` → create, `destroy`/`unfavorite` → destroy, resto → update); `nutrition_preview` y el cambio de organización no se auditan. Los controladores indican el recurso creado; si no, `params[:id]`.
- `enter` al entrar (y `exit` del anterior si cambia de organización); `exit` al salir y al cerrar sesión con el modo activo.
- Con un `Admin` con sesión, Devise no deja entrar como entrenador (`require_no_authentication`): el `Admin` y el modo siguen y no se escribe ningún evento (fijado por un spec). Si la sesión del `Admin` ya caducó, al entrar como entrenador se limpia la clave sin evento `exit`.

## Expected behavior
- Normal: staff → ficha → «Abrir panel» → panel de esa organización con barra; crea/edita como owner; «Salir» → ficha con eventos enter, acciones, exit.
- Edge: organización borrada con modo activo → se limpia la clave y vuelve a `/admin`. Staff sin modo en `/admin/panel` → `/admin` (como hoy).
- Failure: un entrenador que hace `POST …/support` vuelve a su panel sin modo; recurso de otra organización → 404; respuesta 422 → sin evento.

## Expected output
Migraciones `support_events` + `invitations.invited_by_id` nulo; modelo `SupportEvent`; PORO `SupportActor`; controladores/vistas del panel con `panel_actor`/`panel_author`; i18n `es`/`en`; request specs; manual.

## Success criteria
- Criterios de aceptación del ticket; RSpec, RuboCop y Brakeman en verde.

## Architectural impact
- Affected services: backend
- Referenced decisions: `coach-web-session-warden-scope`, `pundit-scope-first-then-authorize`, `permission-matrix-single-poro`
- Requires a new decision?: yes (`staff-support-mode-actor`)

## Verification without automated tests
### Manual flow
1. `admin@nutriforma.dev` → Organizaciones → Estudio Vidal → «Abrir panel»; crear un bloque; «Salir».
### What to check
- DB: filas `support_events` enter/create/exit. UI: barra en todas las pantallas, también a 390 px.

## Risks
- Código que asume `current_coach`: sustituir por `panel_actor`/`panel_author` y cubrir cada pantalla con un spec en modo soporte.
