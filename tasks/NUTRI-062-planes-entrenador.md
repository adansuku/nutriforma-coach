# NUTRI-062: Planes para entrenadores (límites por número de clientes)

- **Área:** backend · **Tipo de rama:** `feature`
- **Prioridad:** 🟡 baja · **Depende de:** NUTRI-043, NUTRI-036
- **Épica:** [Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) · visión en `docs/11-plataforma-entrenador/vision.md`

## Problema

La herramienta premium se cobra al entrenador.

## Objetivo

Planes Starter/Pro/Studio con límites (clientes, miembros, cuota de IA e imágenes) y cobro con Stripe.

## Alcance

### Dentro
- Modelo de plan y límites aplicados en API.
- Cobro con Stripe (aparcado hasta tener cuenta).

## Criterios de aceptación
- Superar el límite de clientes del plan devuelve un error claro.
- Tests en verde (RSpec / Jest según área), contrato de API y esquema actualizados, textos vía i18n.
