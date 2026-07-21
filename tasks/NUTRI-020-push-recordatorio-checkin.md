# NUTRI-020: Notificaciones push — recordatorio de check-in semanal

- **Área:** mobile + backend · **Tipo de rama:** `feature`
- **Prioridad:** 🟠 media (retención: el check-in es el bucle central)

## Problema

El check-in semanal es lo que hace de Nutriforma un *coach* y no un generador
estático. Pero si el usuario no recuerda hacerlo, el bucle se rompe y el motor
deja de ajustar. Hoy no hay ningún recordatorio.

Es el mecanismo de retención más importante del producto: sin check-in, no hay
progreso percibido → abandono.

## Objetivo

Recordar al usuario, con una push semanal, que haga su check-in.

## Alcance

### Dentro
- Permisos de notificaciones + registro del push token (Expo Notifications).
- Guardar el token en el backend (nueva columna/tabla; migración aditiva).
- Envío programado: job (Sidekiq — encaja con NUTRI-011) que envía la push a los
  usuarios con plan activo que no han hecho el check-in de la semana.
- Deep-link: la push abre directamente el check-in de la app (coordina con NUTRI-008).
- Respetar preferencia del usuario (poder desactivarlas).

### Fuera
- Otras notificaciones (logros, plan listo) — futuro.

## Decisiones abiertas
- Servicio de push: **Expo Push Notifications** (gratis, integrado) es el camino
  natural para Expo. Confirmar frente a FCM/APNs directo. Documentar en decisions.
- Día/hora del recordatorio (¿lunes por la mañana? ¿configurable?).

## Criterios de aceptación
- El usuario concede permiso y su token se registra en el backend.
- Un job envía la push a quien no ha hecho el check-in semanal.
- La push abre el check-in en la app.
- El usuario puede desactivar las notificaciones.

## Notas
- ⚠️ Leer https://docs.expo.dev/versions/v57.0.0/ (expo-notifications) antes de codar.
- Depende de NUTRI-008 (check-in móvil) para el deep-link; se puede empezar el registro de token antes.
