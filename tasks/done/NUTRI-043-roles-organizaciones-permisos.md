# NUTRI-043: Roles, organizaciones y permisos

- **Área:** backend · **Tipo de rama:** `feature`
- **Prioridad:** 🔴 crítica · **Depende de:** —
- **Épica:** [Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) · visión en `docs/11-plataforma-entrenador/vision.md`

## Problema

La app solo conoce atletas sueltos y staff. Un entrenador no tiene cuenta propia, ni negocio, ni equipo con permisos distintos.

## Objetivo

Cuentas de entrenador, organizaciones y la matriz de permisos de `docs/11-plataforma-entrenador/vision.md §Actores y permisos`.

## Alcance

### Dentro
- Migraciones aditivas: `users.role` (athlete/coach), `organizations`, `memberships(role: owner/coach/assistant)`.
- Registro como entrenador (`POST /v1/auth/register` con `role: coach`) que crea su organización de una persona con él como owner.
- Invitaciones de miembros (`invitations`: token, email, rol, caducidad) con alta y aceptación; el owner cambia roles y da de baja.
- Políticas Pundit y scopes por organización; un recurso de otra organización da 404.
- Contrato en `docs/03-api/` y esquema en `docs/02-datos/` actualizados; textos vía i18n.
- Backoffice: listado y detalle de organizaciones para el staff.
- Request specs de la matriz de permisos completa (cada rol contra cada acción).

### Fuera
- Cobro a entrenadores (NUTRI-062).
- Panel web (NUTRI-050).

## Criterios de aceptación
- Un entrenador se registra, invita a un asistente y este acepta y aparece con su rol.
- Todas las celdas de la matriz de permisos tienen un spec que pasa.
- Tests en verde (RSpec / Jest según área), contrato de API y esquema actualizados, textos vía i18n.
