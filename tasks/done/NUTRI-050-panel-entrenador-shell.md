# NUTRI-050: Panel del entrenador: estructura, navegación y clientes

- **Área:** mobile · **Tipo de rama:** `feature`
- **Prioridad:** 🔴 crítica · **Depende de:** NUTRI-043, NUTRI-044
- **Épica:** [Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) · visión en `docs/11-plataforma-entrenador/vision.md`

## Problema

El entrenador no tiene interfaz.

## Objetivo

Grupo de rutas `(coach)` en la app Expo, desktop-first en web y usable en tablet (`docs/11-plataforma-entrenador/vision.md §Dónde vive cada interfaz`).

## Alcance

### Dentro
- Enrutado por rol tras el login (coach → panel; athlete → app actual).
- Layout de escritorio: barra lateral (Clientes, Calendario, Biblioteca, Bloques, Mensajes, IA, Ajustes) que colapsa en móvil.
- Inicio del entrenador: clientes activos, check-ins pendientes de revisar, sesiones omitidas, alertas.
- Lista y ficha de cliente (perfil, objetivo, lesiones, dieta/alergias, progreso), invitar cliente.
- Ajustes de organización (owner): miembros, roles, invitaciones.
- Sistema de diseño claro (NUTRI-010), i18n, `prefers-reduced-motion`.
- Tests de pantallas; capturas y capítulo del manual del entrenador.

### Fuera
- Editores (NUTRI-051/052).

## Criterios de aceptación
- Un coach entra en la web, ve sus clientes, abre una ficha e invita a uno nuevo.
- Tests en verde (RSpec / Jest según área), contrato de API y esquema actualizados, textos vía i18n.
- Capítulo del manual (`docs/manual/`) y capturas actualizados (desde NUTRI-063).
