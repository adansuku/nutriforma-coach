# NUTRI-060: Mensajes entrenador ↔ cliente

- **Área:** backend+mobile · **Tipo de rama:** `feature`
- **Prioridad:** 🟠 media · **Depende de:** NUTRI-044, NUTRI-050
- **Épica:** [Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) · visión en `docs/11-plataforma-entrenador/vision.md`

## Problema

El entrenador necesita comunicarse con el cliente dentro de la herramienta.

## Objetivo

Conversación 1:1 por cliente, con comentarios anclables a una sesión o comida.

## Alcance

### Dentro
- `conversations`/`messages` (texto, adjunto imagen opcional, referencia a sesión/comida, leído).
- API con Pundit (assistant solo lectura); actualización por sondeo (polling) con intervalo; Action Cable como mejora futura.
- UI en panel (Mensajes y ficha) y en la app del cliente.
- Notificación de mensaje nuevo (NUTRI-059 si existe).
- Tests.

## Criterios de aceptación
- Un comentario sobre una sesión aparece en la app del cliente enlazado a esa sesión.
- Tests en verde (RSpec / Jest según área), contrato de API y esquema actualizados, textos vía i18n.
- Capítulo del manual (`docs/manual/`) y capturas actualizados (desde NUTRI-063).
