# Despliegue (Kamal a un VPS)

> Estado: **preparado, sin desplegar**. Todo está listo (NUTRI-064) para
> desplegar con un comando en cuanto el propietario aporte un servidor, un
> dominio y las claves de esta página. El primer despliegue real es NUTRI-031.

## Qué se despliega

Un solo VPS con Docker, gestionado con [Kamal](https://kamal-deploy.org):

| Pieza | Config | Contenedor |
|---|---|---|
| API + panel `/admin` (Rails, Thruster) | `backend/config/deploy.yml` | `backend-web` |
| Sidekiq (trabajos, emails, sidekiq-cron) | rol `job` de `deploy.yml` | `backend-job` |
| Postgres 16 | accesorio `db` | `backend-db` (datos en el host) |
| Redis 7 | accesorio `redis` | `backend-redis` (AOF activado) |
| Web de Expo (app web del deportista) | `backend/config/deploy.web.yml` | `web-web` (nginx) |

`kamal-proxy` publica los dos hosts (`APP_HOST` para la API/admin y `WEB_HOST` para
la web) con HTTPS de Let's Encrypt y solo enruta a un contenedor cuando `/up`
responde 200. Postgres y Redis no exponen puertos: solo se ven por la red Docker de Kamal.

## Lista para el propietario

1. **Servidor**: un VPS Linux (Ubuntu 22.04+/Debian 12, 2 vCPU y 4 GB de RAM como
   mínimo razonable) con IP pública y acceso SSH como `root` por clave. Kamal instala Docker.
2. **DNS**: dos registros A hacia la IP del VPS, `APP_HOST` (p. ej. `api.tudominio.com`)
   y `WEB_HOST` (p. ej. `app.tudominio.com`). Deben resolver antes del primer despliegue
   para que Let's Encrypt emita el certificado. Con Cloudflare, SSL en modo «Full».
3. **Registry de imágenes**: p. ej. `ghcr.io` con un token (PAT con `write:packages`).
4. **Clave SSH de despliegue**: par de claves; la pública en `~/.ssh/authorized_keys` del VPS y la
   privada en el secreto `SSH_PRIVATE_KEY`.
5. **SMTP** (obligatorio: sin él nadie recibe el email de recuperar contraseña y no puede recuperar su cuenta): proveedor (Brevo, Postmark, SES...)
   con host, puerto, usuario y contraseña, y un remitente verificado (`MAILER_FROM`).
6. **Sentry** (opcional): proyecto Rails en sentry.io y su DSN.
7. **Claves de IA** (opcionales): `ANTHROPIC_API_KEY`, `FAL_KEY`, `OPENAI_API_KEY`.
8. Los secretos en **GitHub** (Settings > Secrets and variables > Actions) si se despliega
   desde el workflow, o exportados en el shell si se despliega desde un portátil.

## Secretos y variables

Nada real se escribe en el repo: `backend/config/deploy.yml` lee valores del entorno de quien
despliega (ERB `ENV.fetch`, que falla si falta una obligatoria) y `backend/.kamal/secrets`
solo referencia variables del entorno. En GitHub Actions son secretos del repositorio con
el mismo nombre.

**Obligatorios** (el workflow falla antes de hacer nada y lista los que faltan):

| Variable | Qué es |
|---|---|
| `SSH_PRIVATE_KEY` | clave privada SSH para entrar al VPS (solo en el workflow; en local Kamal usa tu agente SSH) |
| `DEPLOY_HOST` | IP o nombre del VPS |
| `APP_HOST` | host público de la API y del admin, sin `https://` (enlaces de emails, `proxy.host`) |
| `WEB_HOST` | host público de la web de Expo, sin `https://` (CORS, enlace de invitación) |
| `KAMAL_IMAGE` | imagen del backend sin servidor, p. ej. `owner/nutriforma-backend` |
| `KAMAL_WEB_IMAGE` | imagen de la web, p. ej. `owner/nutriforma-web` |
| `KAMAL_REGISTRY_USERNAME`, `KAMAL_REGISTRY_PASSWORD` | usuario y token del registry |
| `RAILS_MASTER_KEY` | descifra `config/credentials.yml.enc` (`backend/config/master.key`, nunca en git) |
| `BACKEND_DATABASE_PASSWORD` | contraseña de Postgres: la usa el accesorio (`POSTGRES_PASSWORD`) y la app (`config/database.yml`) |

**Opcionales**:

| Variable | Por defecto | Para qué |
|---|---|---|
| `KAMAL_REGISTRY_SERVER` | `ghcr.io` | servidor del registry |
| `MAILER_FROM` | `Nutriforma <no-reply@nutriforma.app>` | remitente de los emails |
| `SMTP_ADDRESS`, `SMTP_PORT` (587), `SMTP_USERNAME`, `SMTP_PASSWORD` | vacío | envío de emails (recuperar contraseña, avisos); **sin `SMTP_ADDRESS` solo se escriben en el log y nadie puede recuperar su cuenta** |
| `SENTRY_DSN` | vacío | monitorización de errores; sin DSN Sentry no se activa (`SENTRY_TRACES_SAMPLE_RATE`, 0.1, solo si se añade a `env.clear`) |
| `RAILS_LOG_LEVEL` | `info` | nivel de log. **No usar `debug` en producción**: registra el cuerpo de los emails, incluido el enlace de recuperar contraseña |
| `EXPO_PUBLIC_TERMS_URL`, `EXPO_PUBLIC_PRIVACY_URL` | `https://nutriforma.app/terms` y `/privacy` (provisionales) | enlaces a los términos y a la política de privacidad en la app (NUTRI-035); se fijan al compilar la web. La de privacidad llega también al backend como `PRIVACY_POLICY_URL` (alta web y «Mi cuenta» del panel, NUTRI-103). **Definirlas antes de lanzar** si las páginas están en otra dirección |
| `ANTHROPIC_API_KEY` | vacío | generación de texto con IA (NUTRI-055/056) |
| `FAL_KEY`, `OPENAI_API_KEY` | vacío | imágenes con fal.ai (por defecto) o OpenAI Images (NUTRI-057) |
| `AI_MODEL`, `AI_BLOCK_MODEL`, `AI_MONTHLY_TOKEN_LIMIT` | `config/ai.yml` | modelos y tope mensual de la IA (añadir a `env.clear` si hace falta) |
| `DEVISE_JWT_SECRET_KEY` | `secret_key_base` | firma de los JWT; `deploy.yml` no la pasa: para usar una propia, añadirla a `env.secret` y a `.kamal/secrets` (nunca vacía) |

Fijadas en `deploy.yml` (no hay que darlas): `DATABASE_HOST=backend-db`, `DATABASE_PORT=5432`,
`REDIS_URL=redis://backend-redis:6379/0`, `CORS_ORIGINS` y `APP_WEB_URL` (= `https://WEB_HOST`; además es el origen del enlace del email de recuperar contraseña),
`RAILS_LOG_FORMAT=json`.

**Enlace de recuperar contraseña (NUTRI-033):** lleva un token de un solo uso en la
query string (`/reset-password?token=...`). El nginx de la web ya está configurado para
no registrarla, pero **el proxy que haya delante de la web (Traefik/kamal-proxy, CDN,
balanceador) sí registra las query strings** por defecto: revisar que no se guarden o
se rotan con poca retención. Con `RAILS_LOG_LEVEL=debug` el token también aparece en
el log de Rails, en el cuerpo del email.

Las claves opcionales quedan vacías si no se definen (`.kamal/secrets` usa `X=$X`): Kamal no
falla y la app usa el cliente o proveedor de prueba (el panel de estilos indica «Proveedor de
prueba: falta FAL_KEY»).

## Cómo desplegar

Primera vez (desde `backend/`, con las variables exportadas y `config/master.key` presente):

```bash
bin/kamal setup                              # instala Docker, arranca Postgres, Redis y el proxy, y despliega el backend
bin/kamal deploy -c config/deploy.web.yml    # construye y publica la web de Expo
```

Después, desde GitHub: **Actions > Deploy > Run workflow** (elige `backend`, `web` o `both`). El
workflow es manual (`workflow_dispatch`), comprueba que están los secretos obligatorios y, si
falta alguno, falla en el primer paso con la lista. Escribe `config/master.key` desde el secreto,
configura SSH y ejecuta `kamal deploy`. Ojo: el workflow **no** hace `setup`; la primera vez se
hace a mano como arriba.

Al arrancar el contenedor web, `bin/docker-entrypoint` ejecuta `bin/rails db:prepare` (crea y migra
las bases `backend_production`, `_cache`, `_queue` (sin uso) y `_cable`) y `bin/rails catalog:sports` (idempotente:
completa iconos, tipos de sesión y métricas del catálogo de deportes tras migrar). Con la base
recién creada, `db:prepare` también carga el catálogo completo (`db/seeds.rb`); para recargarlo más
adelante: `bin/kamal app exec "bin/rails catalog:seed"`. Como este arranque puede tardar,
`deploy_timeout` es de 120 s.

**Manual interno** (NUTRI-040): `db/seeds.rb` también carga sus entradas, pero solo con la base
recién creada. En un despliegue que ya tenía base de datos, y cuando una versión añada entradas
nuevas, ejecutar `bin/kamal app exec "bin/rails manual:seed"`: crea las que faltan y nunca
sobrescribe lo editado en el panel (una entrada inicial borrada vuelve a crearse).

**Primer administrador**: en producción no se crea ninguno por defecto. Tras el primer despliegue,
abrir `bin/kamal console` y crearlo con una contraseña fuerte:

```ruby
Admin.create!(email: "tu@email.com", name: "Tu nombre", role: "superadmin", password: "...")
```

Para validar la configuración sin tocar nada (con variables de ejemplo):

```bash
bin/kamal config --version=test
bin/kamal config --version=test -c config/deploy.web.yml
```

## Cómo operar

```bash
bin/kamal logs                  # logs de la app (JSON, una línea por evento)
bin/kamal logs -r job           # logs de Sidekiq
bin/kamal console               # consola de Rails
bin/kamal accessory logs db     # logs de Postgres
bin/kamal rollback <versión>    # volver a una versión anterior
```

Copias de seguridad: los datos de Postgres están en el host (directorio `backend-db/data`,
accesorio `db`) y los ficheros de Active Storage en el volumen `backend_storage`. No hay
copias automáticas todavía: hacer `pg_dump` periódico a un sitio externo es trabajo pendiente.

## Web de Expo

`mobile/Dockerfile.web` ejecuta `npx expo export --platform web` y sirve `dist/` con nginx
(`mobile/nginx.conf`: caché larga de `/_expo/`, `try_files` con respaldo a `index.html` y `/up`
para el healthcheck). La URL de la API (`EXPO_PUBLIC_API_BASE=https://APP_HOST`) se fija en
tiempo de compilación en `deploy.web.yml`; si cambia `APP_HOST` hay que volver a desplegar la web.

## Monitorización y logs

- **Healthcheck**: `GET /up` (Rails) en el backend y en nginx; el proxy no enruta a un contenedor
  hasta que responde 200.
- **Sentry**: se activa solo con `SENTRY_DSN` (`config/initializers/sentry.rb`).
- **Logs estructurados**: con `RAILS_LOG_FORMAT=json` (activo en `deploy.yml`) cada línea es un
  objeto JSON con `time`, `level`, `message` y `tags` (id de petición); implementación en
  `backend/lib/logging/json_formatter.rb`. Sin la variable, formato de texto de Rails.

## Almacenamiento de ficheros

Active Storage guarda en disco (`config/storage.yml`, servicio `local`) las
imágenes de referencia de los estilos y las previsualizaciones generadas
(NUTRI-057). En producción, `/rails/storage` es el volumen con nombre
`backend_storage` de cada servidor (`volumes` en `deploy.yml`), para que los
ficheros sobrevivan a los despliegues; el `Dockerfile` crea `storage/` con el
usuario `rails` como dueño.

**Provisional:** un volumen local no sirve con varios servidores web ni tiene
copia de seguridad. Antes de eso hay que pasar a un bucket compatible con S3 y
quitar el volumen.

## Trabajos en segundo plano

Active Job usa **Sidekiq + Redis** en todos los entornos (`config/application.rb`);
no hay Solid Queue. En producción hace falta un proceso `bundle exec sidekiq`
(rol `job` de Kamal, ya activo en `deploy.yml`): ejecuta las generaciones con IA,
las previsualizaciones de imagen, los emails y las tareas de sidekiq-cron
(resumen diario, inactividad y el barrido de generaciones colgadas).
