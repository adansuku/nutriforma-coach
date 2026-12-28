# NUTRI-059: Notificaciones del entrenador, email y preferencias

- **Área:** backend (+ backoffice) + mobile (app del cliente) · **Tipo de rama:** `feature`
- **Prioridad:** 🟠 media-alta · **Depende de:** NUTRI-029, NUTRI-044, NUTRI-073
- **Épica:** [Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) · visión en `docs/11-plataforma-entrenador/vision.md`

> **Cambio del 2026-12-17 (decisión del propietario):** el panel del entrenador vive en el
> backoffice web **`/admin`** (ERB + Hotwire, NUTRI-073), no en la app Expo. Todo lo que
> este ticket diga «en el panel» se construye ahí, con escritorio primero y adaptado a
> móvil. La app es solo del deportista. Ver `vision.md` § Dónde vive cada interfaz.

## Problema

El entrenador no se entera de lo que hacen sus clientes y el cliente no sabe cuándo cambia su plan.

## Objetivo

Ampliar los avisos de NUTRI-029 con los eventos y canales de `docs/11-plataforma-entrenador/vision.md §Notificaciones`.

## Alcance

### Dentro
- Eventos de entrenador y de cliente listados en la visión; un único punto de emisión (`Notify`) para in-app/email/push.
- Email con ActionMailer + plantillas i18n; `letter_opener` en dev; proveedor SMTP por ENV (sin credenciales reales el envío queda en log).
- Preferencias por tipo y canal (API + pantallas en panel y app).
- Resumen diario por email para el entrenador (job programado).
- Push: solo el gancho (NUTRI-038 aparcado).
- Tests.

### Fuera
- Push real (NUTRI-038).

## Criterios de aceptación
- Un check-in enviado genera aviso in-app y email (en log) al entrenador según sus preferencias.
- Tests en verde (RSpec / Jest según área), contrato de API y esquema actualizados, textos vía i18n.
- Capítulo del manual (`docs/manual/`) y capturas actualizados (desde NUTRI-063).
