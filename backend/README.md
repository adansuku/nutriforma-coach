# Nutriforma — Backend (Rails 8 API)

API del MVP 1 de Nutriforma. Ver documentación de producto y técnica en `../docs/`.

## Stack

Rails 8 (API) · PostgreSQL · Sidekiq + Redis · RSpec · panel propio en ERB + Hotwire (admin) · Kamal (deploy) · Sentry (monitorización). Detalle en `../docs/04-stack/stack-tecnologico.md`.

## Arranque en desarrollo

Requisitos: Ruby 3.4, Docker.

```bash
# 1. Levantar Postgres (5433) y Redis (6381) — desde la raíz del repo
docker compose up -d

# 2. Instalar dependencias y preparar la base de datos
cd backend
bundle install
bin/rails db:prepare

# 3. Arrancar el servidor
bin/rails server
```

Health check: `GET /up`. API versionada bajo `/v1`.

> Puertos no estándar (Postgres 5433, Redis 6381) para no colisionar con otras apps Rails locales.

## Tests y calidad

```bash
bundle exec rspec          # tests
bundle exec rubocop        # estilo
bundle exec brakeman       # seguridad
```

La cobertura (SimpleCov) se genera en `coverage/` tras correr RSpec.

## Estructura (arquitectura SOLID)

- `app/controllers/v1/` — controladores finos de la API.
- `app/services/` — casos de uso (service objects).
- `app/queries/` — consultas complejas (query objects).
- `app/serializers/` — respuestas de la API.
- `app/domain/rules/` — motor de reglas (POROs puros, sin dependencias de Rails).

Convenciones e idioma: ver `../CLAUDE.md`.
