# Despliegue (Kamal a VPS)

> Estado: **esqueleto**. `backend/config/deploy.yml` aún tiene servidor, registry y
> dominio de ejemplo. El despliegue completo (accesorios Postgres/Redis, rol de
> Sidekiq, workflow) es NUTRI-064 y el primer despliegue real NUTRI-031. Este
> documento lista lo que el propietario tiene que aportar y se amplía con esos tickets.

## Secretos y variables

Los secretos nunca se escriben en el repo: Kamal los lee de `backend/.kamal/secrets`,
que solo referencia variables del entorno de quien despliega (o un gestor de
contraseñas). En GitHub Actions serán secretos del repositorio.

| Variable | Obligatoria | Para qué | Conectada en `deploy.yml` |
|---|---|---|---|
| `KAMAL_REGISTRY_PASSWORD` | sí | token del registry de imágenes | sí (`registry.password`) |
| `RAILS_MASTER_KEY` | sí | descifra `config/credentials.yml.enc` (`config/master.key`, nunca en git) | sí (`env.secret`) |
| `BACKEND_DATABASE_PASSWORD` | sí | contraseña de Postgres en producción (`config/database.yml`) | no, NUTRI-064 |
| `REDIS_URL` | sí | Redis de Sidekiq (trabajos, sidekiq-cron) | no, NUTRI-064 |
| `APP_HOST` | recomendada (por defecto `example.com`) | host público de los enlaces de los emails | sí (`env.clear`, de ejemplo) |
| `SMTP_ADDRESS`, `SMTP_PORT`, `SMTP_USERNAME`, `SMTP_PASSWORD`, `MAILER_FROM` | no | envío de emails; sin `SMTP_ADDRESS` solo se escriben en el log | no, NUTRI-064 |
| `SENTRY_DSN`, `SENTRY_TRACES_SAMPLE_RATE` | no | monitorización; sin DSN Sentry no se activa | no, NUTRI-064 |
| `CORS_ORIGINS` | no | orígenes permitidos de la API (lista separada por comas) | no, NUTRI-064 |
| `APP_WEB_URL` | no | origen de la web del deportista (enlace de invitación) | comentada |
| `DEVISE_JWT_SECRET_KEY` | no | firma de los JWT; por defecto usa `secret_key_base` | no |
| `ANTHROPIC_API_KEY` | no | generación de texto con IA (NUTRI-055/056) | sí (`env.secret`, vacía si no se define) |
| `AI_MODEL`, `AI_BLOCK_MODEL`, `AI_MONTHLY_TOKEN_LIMIT` | no | modelos y tope mensual de la IA (`config/ai.yml`) | no |
| `FAL_KEY` | no | imágenes con fal.ai, proveedor por defecto (NUTRI-057) | sí (`env.secret`, vacía si no se define) |
| `OPENAI_API_KEY` | no | imágenes con OpenAI Images (NUTRI-057) | sí (`env.secret`, vacía si no se define) |

Las claves de IA son opcionales: `.kamal/secrets` las define como `FAL_KEY=$FAL_KEY`,
así que si no están en el entorno quedan vacías, Kamal no falla y la app usa el
cliente o proveedor de prueba (el panel de estilos lo indica: «Proveedor de
prueba: falta FAL_KEY»).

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
(rol `job` de Kamal, comentado hasta NUTRI-064): ejecuta las generaciones con IA,
las previsualizaciones de imagen, los emails y las tareas de sidekiq-cron
(resumen diario, inactividad y el barrido de generaciones colgadas).
