# NUTRI-015: Despliegue con Kamal (staging)

- **Área:** infraestructura · **Tipo de rama:** `chore`
- **Prioridad:** 🟡 baja

## Contexto

La gema `kamal` está en el `Gemfile` y el stack define despliegue Docker a VPS
con Kamal (`docs/04-stack/`), pero no hay despliegue montado.
`plan-arranque.md` § Fase 6 lo pide: staging + producción, monitorización
completa y QA end-to-end.

Sin un entorno desplegado no se puede: probar la app móvil contra algo que no
sea el portátil, enseñar el producto a inversores/early adopters (uno de los
objetivos declarados en `docs/08-diseno/`), ni validar el flujo real.

## Objetivo

Un staging estable y accesible, con el camino a producción trazado.

## Alcance

### Dentro
- Configuración de Kamal para staging (VPS, registry, secretos).
- Postgres y Redis gestionados o en el mismo host, con **backups**.
- Variables de entorno y secretos fuera del repo.
- Sentry activo en staging (el initializer ya existe).
- Health check `/up` enganchado a un uptime monitor.
- Despliegue desde CI o comando documentado en el README.
- Apuntar la app móvil a staging vía `EXPO_PUBLIC_API_BASE` (encaja con NUTRI-004).

### Fuera
- Producción — mismo camino una vez staging esté probado.
- Escalado horizontal.

## Criterios de aceptación
- `kamal deploy` publica una versión funcional accesible por HTTPS.
- La app móvil puede apuntar a staging cambiando una variable.
- Hay backup de base de datos verificado (probar una restauración, no solo
  configurarla).

## Notas
- ⚠️ Primer despliegue = primeros datos reales. A partir de aquí, la regla de
  `CLAUDE.md` sobre operaciones destructivas en BD pasa a ser crítica: nada de
  `db:reset`, `db:drop` ni migraciones que borren columnas sin autorización
  explícita.
