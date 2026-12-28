# Demo gratuita en Render y Neon

> Es la **demo pública** del proyecto, sin coste. El despliegue de producción
> sigue siendo Kamal sobre un VPS ([despliegue.md](despliegue.md)); nada de esta
> página lo cambia. Decisión en `context/decisions/demo-deploy-render-neon.md`.

## Qué se despliega

| Pieza | Dónde | Plan |
|---|---|---|
| API y panel `/admin` (Rails), con Sidekiq dentro de Puma | Render, servicio web Docker `nutriforma-coach-api` | Free |
| Cola de Sidekiq | Render Key Value, la instancia que ya tenga el workspace | Free |
| App del deportista en modo web (export de Expo) | Render, sitio estático `nutriforma-coach-app` | Gratis |
| Postgres | Neon, un proyecto con una base de datos | Free |

Los dos servicios web están descritos en [`render.yaml`](../../render.yaml) (un
Blueprint). Postgres va en Neon porque el Postgres gratuito de Render se borra a
los 30 días. Redis no se crea desde el Blueprint porque un workspace solo tiene
**una** instancia Key Value gratuita: se usa la que exista, y si la comparte con
otra aplicación, con un número de base de datos propio en la URL
(`redis://<instancia>:6379/5`).

## En qué se diferencia de producción

Todo se activa con variables de entorno; sin ellas el backend se comporta igual
que con Kamal.

| Variable | Efecto |
|---|---|
| `DATABASE_URL` | Una sola base de datos: `config/database.yml` no define las de caché, cola ni cable. La caché pasa a memoria (`production.rb`) y Action Cable a `async` (`cable.yml`). |
| `SIDEKIQ_EMBEDDED=1` | Puma arranca Sidekiq en su mismo proceso (`config/puma.rb`), con la cola `default` y el calendario de sidekiq-cron. `SIDEKIQ_CONCURRENCY` (2 por defecto) fija sus hilos. |
| `APP_ENV=staging` | Permite datos de demo en un despliegue en modo producción (`Demo::Guard`). |
| `DEMO_SEED_ON_BOOT=1` | Al arrancar el contenedor se ejecuta `bin/rails demo:ensure`: crea la demo si no existe o si tiene más de `DEMO_MAX_AGE_DAYS` días (7 por defecto). El plan gratuito no tiene consola ni tareas sueltas. |
| `SECRET_KEY_BASE` | La genera Render. Sustituye a `RAILS_MASTER_KEY`: el código no lee las credenciales cifradas. |
| `HTTP_PORT=10000` | Puerto en el que escucha Thruster; es al que enruta Render. |

## Límites del plan gratuito

- El servicio web **se duerme a los 15 minutos** sin tráfico y tarda cerca de un
  minuto en despertar. En cada arranque se ejecutan `db:prepare`,
  `catalog:sports` y `demo:ensure`.
- **El disco no persiste**: lo subido o generado con Active Storage (imágenes de
  IA, PDF exportados) se pierde en cada despliegue o reinicio. Las imágenes del
  catálogo son URLs externas y no se ven afectadas.
- **Sin email**: Render bloquea los puertos SMTP salientes en el plan gratuito.
  Sin `SMTP_ADDRESS` los emails solo se escriben en el log, así que no funciona
  la recuperación de contraseña. La demo se usa con las cuentas de prueba.
- Key Value gratuito no guarda nada en disco: un trabajo encolado se pierde si
  la instancia se reinicia. Si la instancia es compartida, también comparten sus
  25 MB y sus 50 conexiones, y su política de memoria puede expulsar trabajos.
- Un solo proceso: no definir `WEB_CONCURRENCY`, porque Sidekiq embebido y la
  caché en memoria dan por hecho que solo hay uno.

## Primer despliegue

1. **Neon**: crear un proyecto en la región de Fráncfort (`aws-eu-central-1`) y
   copiar la cadena de conexión **directa** (sin `-pooler` en el host).
2. **Render**: si el workspace no tiene Key Value, crear una instancia gratuita
   en la misma región. Copiar su URL **interna**.
3. *New > Blueprint*, elegir este repositorio y la rama. Render lee
   `render.yaml`, pide `DATABASE_URL` (la cadena de Neon) y `REDIS_URL` (la URL
   interna de Key Value) y crea los dos servicios.
4. Comprobar las URLs que asigna Render. Si no son
   `nutriforma-coach-api.onrender.com` y `nutriforma-coach-app.onrender.com`
   (añade un sufijo cuando el nombre está cogido), corregir en el Dashboard
   `APP_HOST`, `APP_WEB_URL` y `CORS_ORIGINS` en la API y `EXPO_PUBLIC_API_BASE`
   en el sitio estático, y volver a desplegar los dos.
5. El primer arranque carga el esquema, el catálogo y la demo. Cuando `/up`
   responde 200, el panel está en `https://<api>/admin` y la app en
   `https://<app>`.

Las cuentas de demo y su contraseña están en [README.dev.md](../../README.dev.md)
(«Datos de demo»). Para activar la IA real, añadir `ANTHROPIC_API_KEY` (y
`FAL_KEY` u `OPENAI_API_KEY` para imágenes) en el Dashboard del servicio web;
sin ellas se usan los proveedores de prueba.

## Probarlo en local

```bash
docker build -t nutriforma-backend backend
docker network create nutri-demo
docker run -d --name nutri-demo-pg --network nutri-demo -e POSTGRES_PASSWORD=demo -e POSTGRES_DB=demo postgres:16
docker run -d --name nutri-demo-redis --network nutri-demo redis:7
docker run --rm --network nutri-demo -p 10000:10000 \
  -e DATABASE_URL=postgres://postgres:demo@nutri-demo-pg/demo \
  -e REDIS_URL=redis://nutri-demo-redis:6379/0 \
  -e SECRET_KEY_BASE=$(openssl rand -hex 64) \
  -e HTTP_PORT=10000 -e SIDEKIQ_EMBEDDED=1 \
  -e APP_ENV=staging -e DEMO_SEED_ON_BOOT=1 \
  nutriforma-backend
```

El panel queda en `http://localhost:10000/admin` (en modo producción redirige a
HTTPS salvo que el proxy indique lo contrario; para probar con `curl` añade
`-H "X-Forwarded-Proto: https"`).
