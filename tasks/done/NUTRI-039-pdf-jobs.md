# NUTRI-039: Exportar e imprimir el plan en PDF (+ jobs de Sidekiq)

- **Área:** backend (+ backoffice) + mobile · **Tipo de rama:** `feature`
- **Prioridad:** 🟠 media · **Depende de:** NUTRI-053 (calendario), NUTRI-054 (plan del entrenador en la app)
- **Origen:** ticket original (stack: Grover/Prawn) ampliado por el propietario el
  2026-12-18: «deberíamos poder exportar un PDF con el plan por si alguien quiere
  imprimirlo».

## Problema

No hay forma de sacar el plan de la pantalla. Un entrenador quiere entregar a su
cliente el plan impreso (o enviárselo en PDF), y un cliente quiere tenerlo en
papel en el gimnasio, en la pista o pegado en la nevera.

Además, Sidekiq está configurado pero `app/jobs/` solo tiene
`application_job.rb`: el trabajo pesado va dentro del request.

## Alcance

### Dentro

**PDF del plan**
- **Desde el panel del entrenador** (`/admin/panel`, ficha del cliente y
  calendario): botón «Exportar PDF» con rango (esta semana, próximas 4 semanas
  o fechas) y contenido (entreno, dieta o ambos). Lo pueden usar quienes ven al
  cliente según la matriz de permisos (el asistente también, en solo lectura).
- **Desde la app del deportista**: «Descargar PDF» o «Imprimir» del plan de la
  semana, en Hoy o en Perfil. En la web, el enlace abre el PDF; en el teléfono,
  la hoja de compartir del sistema.
- **Contenido**, legible en papel A4 y en blanco y negro:
  - portada breve: cliente, entrenador y organización, fechas, objetivo;
  - **entreno** por día: sesión, ejercicios con las métricas de **su deporte**
    (series × repeticiones y peso, rondas y tiempos, distancia y desnivel…),
    descansos y notas del entrenador; casillas para marcar a mano;
  - **dieta** por día: comidas con su horario, receta, cantidades y macros del
    día, sin alérgenos del cliente; lista de la compra de la semana como anexo
    si encaja;
  - pie con fecha de generación y número de página.
- Identidad visual del sistema claro (`docs/08-diseno/`), sobria para imprimir.
- Generación: default **Grover** (HTML + CSS de impresión, reutiliza vistas
  ERB) si Chromium cabe en la imagen de Docker sin romper `bin/dev`, el CI y
  Kamal; si no, **Prawn**. Decidirlo y anotarlo en `AUTOPILOT.md` y
  `context/decisions/`.
- Un rango corto (1 semana) puede ir síncrono; uno largo va en un **job** que
  deja el PDF listo y avisa (aviso en el panel o en la app; Active Storage con
  caducidad).
- Endpoint de la API para la app (`GET /plans/pdf?from=&to=&include=`),
  documentado en `docs/03-api/contrato-api.md`; ruta del panel con Pundit (404
  entre organizaciones).

**Jobs de Sidekiq**
- Job de regeneración de planes tras un check-in (hoy va en `ProcessCheckin`),
  sin bloquear la respuesta. **Default:** solo la regeneración pasa a
  asíncrona; `POST …/generate` sigue devolviendo el plan hecho, así que el
  contrato de la app no cambia.
- Reintentos y errores visibles en Sentry. Specs de los jobs.

**Manual**: capítulos del entrenador y del cliente («Imprimir el plan»), con
captura del PDF.

### Fuera
- Enviar el PDF por email al cliente (posible ticket aparte, usa NUTRI-059).
- Exportar plantillas o bloques sueltos de la biblioteca.

## Criterios de aceptación
- El entrenador exporta 4 semanas de entreno y dieta de un cliente y obtiene
  un PDF A4 legible en blanco y negro, con las métricas propias del deporte
  (probado con un cliente de gimnasio, uno de pádel y uno de trail).
- El deportista descarga desde la app el PDF de su semana.
- Ningún usuario puede exportar el plan de un cliente que no ve (404).
- Un check-in dispara la regeneración sin bloquear la respuesta; los jobs
  fallidos se reintentan y se reportan.
- RSpec (request, policy, job, servicio del PDF), RuboCop, Brakeman,
  typecheck, lint y Jest en verde; textos vía i18n (`es`).

## Referencias
- `docs/08-diseno/` (identidad visual) · `docs/04-stack/` (Grover/Prawn) ·
  `docs/11-plataforma-entrenador/vision.md` (matriz de permisos)
