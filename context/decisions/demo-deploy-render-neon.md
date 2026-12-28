# Demo pública gratuita en Render y Neon, en un solo proceso

## Contexto
El despliegue con Kamal (NUTRI-064) necesita un VPS y sigue aparcado
(NUTRI-031). Hace falta una demo pública sin coste: panel `/admin`, API y la app
del deportista en modo web. Los planes gratuitos no dan worker en segundo plano,
consola ni disco persistente, y el Postgres gratuito de Render caduca a los 30 días.

## Decisión
Un Blueprint (`render.yaml`) con dos servicios gratuitos de Render (web Docker y
sitio estático con el export de Expo), Postgres en Neon y Redis en la instancia
Key Value gratuita del workspace (solo hay una por workspace: si ya la usa otra
aplicación, se comparte con otro número de base de datos). El backend
entra en un modo de un solo proceso activado por variables de entorno:
`DATABASE_URL` (una base de datos, caché en memoria, cable `async`),
`SIDEKIQ_EMBEDDED=1` (Sidekiq dentro de Puma) y `DEMO_SEED_ON_BOOT=1` con
`APP_ENV=staging` (`demo:ensure` al arrancar). Sin esas variables nada cambia.

## Alternativas
- **Postgres gratuito de Render**: se cablea solo desde el Blueprint, pero se
  borra a los 30 días y la demo debe durar más.
- **Worker de Sidekiq aparte**: es lo que hace producción; en Render es de pago.
- **Mantener Solid Cache y Solid Cable en la base única**: exige crear sus tablas
  fuera de `db:prepare` (solo existen como `cache_schema.rb` y `cable_schema.rb`).
  La caché solo la usan tres `rate_limit` y no hay canales de Action Cable.
- **VPS con Kamal**: sin cambios de código, pero tiene coste y mantenimiento.

## Consecuencias
- El modo de un solo proceso no admite `WEB_CONCURRENCY`: la caché en memoria y
  Sidekiq embebido dan por hecho un único proceso.
- La demo se duerme a los 15 minutos, no envía emails y pierde los ficheros
  subidos o generados en cada reinicio.
- Producción sigue siendo Kamal; si algún día se usa una base gestionada allí,
  revisar que `DATABASE_URL` también cambia caché y cable.
- Detalle y pasos en `docs/04-stack/despliegue-render.md`.
