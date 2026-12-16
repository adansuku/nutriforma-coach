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

### Fuera
- Ejecutar el despliegue real (NUTRI-031, aparcado).

## Criterios de aceptación
- `kamal config` valida la configuración en local con secretos de ejemplo y el workflow existe.
- Tests en verde (RSpec / Jest según área), contrato de API y esquema actualizados, textos vía i18n.
