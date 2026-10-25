# NUTRI-039: PDF de planes + jobs de Sidekiq

- **Área:** backend · **Tipo de rama:** `feature`
- **Prioridad:** 🟡 baja

## Problema

Sidekiq está configurado (`config/initializers/sidekiq.rb`, Redis en marcha),
pero `app/jobs/` **solo contiene `application_job.rb`**: no hay ni un job.
Tampoco hay generación de PDF, aunque el stack la contempla (Grover/Prawn) y
`plan-arranque.md` § Fase 3.4 y 4.3 la piden.

Hoy la generación de planes es síncrona dentro del request. Funciona con un
catálogo pequeño; con catálogo real y varios usuarios, es un riesgo de timeout.

## Objetivo

Trabajo pesado fuera del ciclo de request, y planes exportables a PDF.

## Alcance

### Dentro
- Job de regeneración de planes tras un check-in (hoy va en `ProcessCheckin`).
- Generación de PDF del plan de entreno y del de nutrición (Grover o Prawn —
  decidir; Grover da mejor maquetación desde HTML y encaja con `docs/08-diseno/`).
- Endpoint o enlace de descarga del PDF.
- Manejo de errores y reintentos; visibilidad en Sentry.
- Specs de los jobs.

### Fuera
- Envío del PDF por email — ticket aparte si se quiere.

## Decisiones abiertas
- ¿La generación de plan pasa a ser asíncrona **siempre**, o solo la regeneración?
  Afecta al contrato: si `POST /training-plans/generate` deja de devolver el plan
  hecho, la app necesita estado de "generando" y polling. Eso cambia
  `docs/03-api/` y toca a NUTRI-001. **Decidir antes de implementar.**

## Criterios de aceptación
- Un check-in dispara la regeneración sin bloquear la respuesta.
- Se puede descargar el plan en PDF con la identidad visual de marca.
- Los jobs fallidos se reintentan y se reportan.

## Referencias
- `docs/08-diseno/` (identidad visual del PDF) · `docs/04-stack/`
