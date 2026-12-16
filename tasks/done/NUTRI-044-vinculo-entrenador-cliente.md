# NUTRI-044: Vínculo entrenador ↔ cliente e invitaciones

- **Área:** backend+mobile · **Tipo de rama:** `feature`
- **Prioridad:** 🔴 crítica · **Depende de:** NUTRI-043
- **Épica:** [Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) · visión en `docs/11-plataforma-entrenador/vision.md`

## Problema

No hay forma de que un entrenador tenga clientes ni de que un atleta tenga entrenador.

## Objetivo

El entrenador invita a un cliente (email o código/enlace), el cliente acepta desde la app y queda vinculado.

## Alcance

### Dentro
- `coach_clients(organization, coach, client, status: invited/active/archived)` + asignación de asistentes a clientes.
- Invitación de cliente por email y por código corto; un cliente existente acepta, uno nuevo se registra con el código.
- API: invitar, listar clientes (scope por rol), archivar, reasignar entrenador (owner), aceptar invitación (cliente).
- Mobile (cliente): introducir código o abrir enlace, ver «Tu entrenador» en Perfil, desvincularse.
- Un cliente con entrenador deja de recibir planes automáticos del motor salvo que el entrenador lo pida.
- Specs de API y de pantalla.

### Fuera
- Notificaciones (NUTRI-059).

## Criterios de aceptación
- Flujo completo invitación → aceptación → el cliente aparece en la lista del entrenador y no en la de otro.
- Tests en verde (RSpec / Jest según área), contrato de API y esquema actualizados, textos vía i18n.
- Capítulo del manual (`docs/manual/`) y capturas actualizados (desde NUTRI-063).
