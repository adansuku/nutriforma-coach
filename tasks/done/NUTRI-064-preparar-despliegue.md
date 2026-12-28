# NUTRI-064: Preparar el despliegue (Kamal, workflow, web estática) sin credenciales

- **Área:** infra · **Tipo de rama:** `chore`
- **Prioridad:** 🟠 media · **Depende de:** —
- **Épica:** [Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) · visión en `docs/11-plataforma-entrenador/vision.md`

## Problema

No hay forma de desplegar; el despliegue real necesita un VPS que aún no existe.

## Objetivo

Dejar todo listo para desplegar con un comando en cuanto haya servidor y claves.

## Alcance

### Dentro
- Dockerfile de producción del backend revisado (multi-stage, assets, usuario no root), `config/deploy.yml` de Kamal con secretos por ENV, accesorios Postgres/Redis, Sidekiq como rol.
- Build estático de la web de Expo (panel + app web) servido por el mismo proxy o un contenedor nginx.
- Workflow de GitHub Actions `deploy.yml` manual (`workflow_dispatch`) que construye y despliega con Kamal si existen los secretos; si no, falla con un mensaje claro.
- `docs/04-stack/despliegue.md`: qué secretos y qué servidor hacen falta (lista para el propietario).
- Healthchecks, Sentry por ENV, logs estructurados.
- **La imagen de producción no arranca hoy** (visto en NUTRI-068): `config/environments/production.rb` usa `solid_queue` (adaptador y `connects_to`), que no está en el Gemfile, y pisa el adaptador Sidekiq de `application.rb`. Alinearlo con Sidekiq.
- **Emails y tareas programadas** (visto en la review de NUTRI-059): el proceso Sidekiq de producción carga `sidekiq-cron` (resumen diario y cliente inactivo), así que debe arrancar con Redis; y `deploy.yml` debe pasar `APP_HOST`, `MAILER_FROM` y `SMTP_ADDRESS`/`SMTP_PORT`/`SMTP_USERNAME`/`SMTP_PASSWORD` (sin `SMTP_ADDRESS` el email solo queda en el log).
- El `Dockerfile` de producción no ejecuta `assets:precompile`: el CSS de Tailwind/Propshaft del admin no se construye.
- **Catálogo de deportes tras migrar** (visto en la review de NUTRI-049): en una BD ya existente, `db:prepare` solo migra y la migración `CreateSports` inserta las claves sin icono, tipos de sesión ni métricas (`GET /v1/sports` las devolvería vacías y los ejercicios con métricas no validarían). El despliegue debe ejecutar `bin/rails catalog:sports` (idempotente) tras `db:prepare`, p. ej. en el entrypoint o como hook de Kamal.

### Fuera
- Ejecutar el despliegue real (NUTRI-031, aparcado).

## Criterios de aceptación
- `kamal config` valida la configuración en local con secretos de ejemplo y el workflow existe.
- Tests en verde (RSpec / Jest según área), contrato de API y esquema actualizados, textos vía i18n.
