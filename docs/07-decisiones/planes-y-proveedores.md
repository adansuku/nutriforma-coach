# Planes, precios y proveedores

**Versión 1.0 — 2026-10-25.** Cierra las decisiones abiertas de NUTRI-036
(qué incluye cada plan), NUTRI-033 (email), NUTRI-038 (push), NUTRI-039 (PDF)
y NUTRI-031/037 (infraestructura y tiendas).

## 1. Planes

Precios y promesa salen del mockup de venta (`docs/08-diseno/mockup`, sección
«Precios»). El enum ya existe en `users.subscription`: `free · pro · elite`.

| | Gratis — 0 € | Pro — 19,99 €/mes | Elite — 29,99 €/mes |
|---|---|---|---|
| Perfil y onboarding | ✅ | ✅ | ✅ |
| Plan de entreno | 1 (sin regenerar) | Ilimitado | Ilimitado |
| Plan nutricional | 1 básico (sin regenerar) | Ilimitado | Ilimitado |
| Deportes | Running/fuerza | Todos | Todos |
| Ajuste semanal automático | — | ✅ | ✅ |
| Cambios (sustituciones) | 3/semana | Ilimitados | Ilimitados |
| Progreso | Peso, 4 semanas | Todo + microbiota, 12 semanas | Todo + microbiota |
| PDF del plan | — | ✅ | ✅ |
| Revisión mensual con experto | — | — | ✅ (humano) |
| Ajustes supervisados | — | — | ✅ (humano) |

- **Early adopters**: 14,99 €/mes para los primeros usuarios. Se implementa como
  **cupón de Stripe** sobre el precio Pro, no como un producto ni un plan
  aparte. El enum no cambia.
- **Elite hoy se comporta como Pro**: la revisión con experto es un proceso
  humano y el rol de coach no existe todavía. La única diferencia técnica es la
  etiqueta y el flag; cuando exista el flujo de coach se añade sin migración.
- Los precios viven en **Stripe**, no en el código. La app consulta el estado
  (`subscription`) y no muestra importes hardcodeados; la pantalla de pago usa
  Stripe Checkout y el portal de facturación.

## 2. Dónde se aplica el gating

Hoy `subscription` es solo un campo (el backoffice puede cambiarlo); **no hay
ningún límite aplicado**. NUTRI-036 los introduce.

- Se aplica en **servicios de backend**, no en la UI: un endpoint que excede el
  plan responde `403` con `{ error: "subscription_required", required: "pro" }`.
- La app traduce ese código a una hoja de mejora de plan (`t('paywall.*')`);
  nunca decide por su cuenta si algo está permitido.
- Operaciones gratis que **no** se limitan: login, perfil, check-in semanal y
  lectura del plan vigente. Limitar el check-in rompería el bucle del producto.
- Límites concretos: regenerar plan, cambiar de deporte, más de 3 cambios por
  semana, ventana de progreso > 4 semanas, microbiota y PDF → requieren `pro`.

## 3. Proveedores

| Necesidad | Decisión | Por qué | Config |
|---|---|---|---|
| Email transaccional | **Resend**, a través de su relay SMTP | Buena entregabilidad y plan gratuito suficiente. El código usa SMTP genérico (Action Mailer), así que vale cualquier proveedor SMTP (Resend, Brevo, Postmark, SES) sin cambiar código | `SMTP_ADDRESS` (`smtp.resend.com`), `SMTP_PORT`, `SMTP_USERNAME` (`resend`), `SMTP_PASSWORD` (API key), `MAILER_FROM` |
| Push | **Expo Notifications** (EAS) | Ya estamos en Expo; evita montar FCM/APNs a mano y funciona en dev builds | `expo-notifications` + `EAS_PROJECT_ID` |
| PDF del plan | **Prawn** (NUTRI-039; antes se previó Grover) | Chromium + Node suman ~1 GB a la imagen, complican la CI y ponen un navegador por exportación en un único VPS; la maquetación se escribe en Ruby | Exportación corta en la petición, larga en `PlanExportJob`; `app/services/plan_pdf/`, fuentes en `app/assets/fonts/pdf/` |
| Pagos | **Stripe** Checkout + Billing Portal + webhooks | Suscripciones, cupones y facturas sin construir nada | `STRIPE_SECRET_KEY`, `STRIPE_WEBHOOK_SECRET`, price IDs por entorno |
| Hosting | **Kamal 2 + VPS Hetzner CX22** (Docker) | Ya está en el stack; un solo servidor para web + worker + Postgres gestionado o contenedor | `deploy.yml`, secretos en `.kamal/secrets` |
| Tiendas | **EAS Build/Submit** | Build reproducible y envío a App Store/Play sin Xcode local | cuentas de Apple Developer y Google Play (coste anual) |
| Analítica de errores | **Sentry** (opcional MVP) | Un solo SDK, free tier | `SENTRY_DSN` |

Regla: ningún proveedor se integra en la app si puede vivir en el backend. La
app solo habla con nuestra API (excepción: Stripe Checkout y Expo Push, por
diseño de sus SDK).

## 4. Entornos

- **Local**: Docker Compose (`bin/dev`), Postgres 5433, Redis 6381, correo
  capturado en logs (no se envía), Stripe en modo test.
- **Staging**: VPS + Kamal, datos de demo (`NUTRI-030`), Stripe test, Resend en
  modo test, push desactivado.
- **Producción**: mismo Kamal, Stripe live, Resend live, push activo.

## 5. Lo que queda fuera a propósito

- Pagos in-app de App Store/Play (reglas y comisión propias).
- Facturación/contabilidad más allá de las facturas de Stripe.
- Roles de coach y agenda de la revisión Elite (proceso humano por email).
- Multi-idioma de emails: español únicamente en MVP 1 (ver `04-stack/i18n.md`).

## Consecuencia para el backlog

NUTRI-031 (staging), 032 (demo), 033 (reset), 036 (Stripe), 037 (stores),
038 (push) y 039 (PDF) quedan **desbloqueados**: cada uno tiene proveedor,
entorno y contrato de error definidos.
