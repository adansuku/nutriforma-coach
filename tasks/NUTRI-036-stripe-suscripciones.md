# NUTRI-036: Suscripciones con Stripe

- **Área:** backend · **Tipo de rama:** `feature`
- **Prioridad:** 🟡 baja (no bloquea el producto; sí el negocio)

## Problema

La gema `stripe` está en el `Gemfile` y `USER.subscription` existe
(`free`/`pro`/`elite`), pero **no hay ninguna integración**: `grep` de `stripe`
en `app/` no devuelve nada. Hoy la suscripción solo se cambia a mano desde el
admin (`PATCH /admin/users/:id/subscription`).

## Objetivo

Cobrar de verdad: alta, cambio y baja de suscripción sincronizados con Stripe.

## Alcance

### Dentro
- Configuración de Stripe (claves por entorno, nunca en el repo).
- Productos/precios para `pro` y `elite`.
- Checkout y portal de cliente (estrategia web según `docs/04-stack/`).
- **Webhooks** con verificación de firma: `checkout.session.completed`,
  `customer.subscription.updated|deleted`, fallos de pago.
- Sincronizar `USER.subscription` desde Stripe como fuente de verdad.
- Estados de borde: pago fallido, periodo de gracia, cancelación a fin de ciclo.
- Specs con webhooks simulados.

### Fuera
- Pagos in-app de App Store / Play Store (sus reglas y comisiones son otro tema).
- Facturación y contabilidad.

## Decisiones abiertas
- **Qué incluye cada plan.** Sin esto no hay gating posible y NUTRI-005 no puede
  aplicar límites por suscripción. Es decisión de producto, no técnica.

## Criterios de aceptación
- Un usuario puede suscribirse y su `subscription` refleja el estado real en Stripe.
- Una cancelación en Stripe se refleja en la app sin intervención manual.
- Los webhooks verifican firma y son idempotentes.

## Notas
- ⚠️ Nunca commitear claves. Variables de entorno / secretos de Rails.
