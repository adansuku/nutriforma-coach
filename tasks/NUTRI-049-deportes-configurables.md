# NUTRI-049: Deportes configurables (trail, boxeo, pádel, fuerza…)

- **Área:** backend · **Tipo de rama:** `feature`
- **Prioridad:** 🔴 alta · **Depende de:** —
- **Épica:** [Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) · visión en `docs/11-plataforma-entrenador/vision.md`

## Problema

`sport` es un enum cerrado pensado para trail y running; el producto debe servir a cualquier deporte.

## Objetivo

Catálogo de deportes con sus tipos de sesión y métricas, sin romper los datos existentes.

## Alcance

### Dentro
- Tabla `sports` (clave, nombre i18n, icono, tipos de sesión, métricas por ítem) sembrada con: trail, running, fuerza, boxeo, pádel, Hyrox, CrossFit, ciclismo, natación, general.
- Las columnas `sport` actuales siguen siendo strings y validan contra `sports`; los valores existentes se mantienen.
- Ejercicios de ejemplo por deporte nuevo en el seed del catálogo (pocos, de calidad, con imagen de fallback).
- Endpoint `GET /v1/sports`.
- El motor de reglas solo genera automáticamente para los deportes que ya soporta; el resto es planificación manual del entrenador (documentarlo).

### Fuera
- Metodología experta de cada deporte (MVP 2).

## Criterios de aceptación
- Un ejercicio de boxeo con rondas y uno de pádel se guardan y se listan filtrando por deporte.
- Tests en verde (RSpec / Jest según área), contrato de API y esquema actualizados, textos vía i18n.
