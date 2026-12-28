1. Backend + backoffice (Docker)

Desde la raíz del repo:

bin/dev up -d                          # levanta Rails + Postgres + Redis en segundo plano
bin/dev exec web bin/rails db:prepare  # crea la BD y aplica migraciones (solo la primera vez)
bin/dev exec web bin/rails db:seed     # crea el admin de desarrollo y carga el catálogo base

bin/dev logs -f web muestra los logs y bin/dev down lo para todo.

┌──────────────────┬─────────────────────────────────────┐
│                  │                 URL                 │
├──────────────────┼─────────────────────────────────────┤
│ API              │ http://localhost:5002               │
├──────────────────┼─────────────────────────────────────┤
│ Panel web /admin │ http://localhost:5002/admin         │
├──────────────────┼─────────────────────────────────────┤
│ Acceso al admin  │ admin@nutriforma.dev / adminpass123 │
└──────────────────┴─────────────────────────────────────┘

Postgres queda en el puerto 5433 y Redis en el 6381 del host, para no chocar con otras apps.

Emails y tareas en segundo plano (NUTRI-059):
- El servicio worker (Sidekiq) envía los emails y lanza las tareas diarias (resumen del entrenador y clientes inactivos, con sidekiq-cron). bin/dev up -d lo levanta; tras cambiar el Gemfile, bin/dev build web worker.
- En desarrollo los emails no salen: letter_opener los guarda como HTML en backend/tmp/letter_opener (y en el log).
- Probar la recuperación de contraseña (NUTRI-033): con la web en http://localhost:8081 (cd mobile && npx expo start --web --port 8081), entra en /forgot-password, escribe el email de una cuenta y abre el HTML que deja letter_opener en backend/tmp/letter_opener (o copia el enlace del log, bin/dev logs -f web worker). El enlace apunta a APP_WEB_URL, que en desarrollo es http://localhost:8081. Límites: 1 petición por minuto por cuenta y 10 por hora por IP; si los alcanzas, espera. El enlace vale 6 horas y es de un solo uso.
- Probar la recuperación en el panel web (NUTRI-103): en http://localhost:5002/admin/sign_in pulsa «¿Has olvidado tu contraseña?», escribe el email de un miembro (o del staff) y abre el HTML de letter_opener (o el log del worker). El enlace de un miembro apunta a /admin/reset_password?token=… en el propio backend, sin la web de Expo. La respuesta es siempre la misma aunque el email no exista, y valen los mismos límites. «Mi cuenta» está en /admin/panel/account; el enlace de privacidad sale de PRIVACY_POLICY_URL (por defecto https://nutriforma.app/privacy).
- En producción se configuran por ENV: SMTP_ADDRESS, SMTP_PORT (587 por defecto), SMTP_USERNAME, SMTP_PASSWORD, MAILER_FROM (remitente, por defecto Nutriforma <no-reply@nutriforma.app>) y APP_HOST (host público de los enlaces del email). Sin SMTP_ADDRESS el email solo se escribe en el log.

IA e imágenes (NUTRI-055/056/057), claves opcionales:
- ANTHROPIC_API_KEY (generación de texto), FAL_KEY (imágenes con fal.ai, el proveedor por defecto) y OPENAI_API_KEY (imágenes con OpenAI). Sin clave se usa el cliente o proveedor de prueba, así que todo funciona en local sin ellas.
- Para usar una real, expórtala en tu shell o ponla en un .env en la raíz del repo (ignorado por git) y recrea los contenedores: bin/dev up -d web worker. Los trabajos se ejecutan en el worker, que también recibe las claves.
- Las imágenes subidas y generadas (Active Storage) se guardan en backend/storage, dentro del código montado, así que sobreviven a los reinicios; están en .gitignore.

Datos de demo para enseñar el producto (NUTRI-065):

bin/dev exec web bin/rails demo:seed    # crea la organización «Nutriforma Demo Coaching» con equipo, 7 clientes multideporte y actividad
bin/dev exec web bin/rails demo:clear   # borra solo la organización y los usuarios de demo

- demo:seed es idempotente: puedes lanzarlo otra vez y deja la demo como nueva, sin duplicar nada. demo:clear solo toca los datos de demo (incluidos `client.running@` y `client.strength@`, retirados), nunca el resto de la BD.
- NUTRI-115: la demo es multideporte: 7 clientes (2 de gimnasio, 2 de pádel, boxeo, Hyrox y trail), cada uno planificado por su entrenador con una plantilla publicada de Nutriforma de su deporte (`catalog_key`) repetida 8 semanas, más la dieta. Ninguno usa el motor; el deportista suelto (Álex Moreno, running) sí. demo:seed no borra `client.running@` ni `client.strength@` (de la demo anterior): solo `demo:clear` los elimina.
- Si un cliente que no es de demo se unió a la organización y tiene su biblioteca en el plan, las dos tareas paran con un error que dice su email y no borran nada.
- NUTRI-030: demo:seed también crea athlete@demo.nutriforma.dev (Álex Moreno), un deportista sin entrenador ni organización con 8 semanas de uso (plan del motor, entrenos y comidas marcados, 7 check-ins, algunos con ajuste, 8 pesajes, objetivo con fecha, racha y una sustitución) para enseñar la app móvil. demo:clear también lo borra.
- La invitación pendiente es para invited.client@demo.nutriforma.dev: puedes registrarte con ese email para enseñar el alta; demo:seed y demo:clear también borran esa cuenta.
- Contraseña de todas las cuentas: demopass123. Emails (todos @demo.nutriforma.dev):

┌──────────────────────┬───────────────────────────────────────────┐
│ Cuenta               │ Quién es                                  │
├──────────────────────┼───────────────────────────────────────────┤
│ owner@               │ Elena Marín, propietaria                  │
├──────────────────────┼───────────────────────────────────────────┤
│ coach@               │ Pablo Ibáñez, entrenador                  │
├──────────────────────┼───────────────────────────────────────────┤
│ assistant@           │ Marta Soler, asistente                    │
├──────────────────────┼───────────────────────────────────────────┤
│ client.gym@          │ Lucía Herrero, gimnasio (de Pablo Ibáñez) │
├──────────────────────┼───────────────────────────────────────────┤
│ client.gym_fat_loss@ │ Andrés Molina, gimnasio (de Elena Marín)  │
├──────────────────────┼───────────────────────────────────────────┤
│ client.padel@        │ Carla Núñez, pádel (de Pablo Ibáñez)      │
├──────────────────────┼───────────────────────────────────────────┤
│ client.padel_match@  │ Rubén Castaño, pádel (de Elena Marín)     │
├──────────────────────┼───────────────────────────────────────────┤
│ client.boxing@       │ Diego Ramos, boxeo                        │
├──────────────────────┼───────────────────────────────────────────┤
│ client.hyrox@        │ Javier Cortés, Hyrox                      │
├──────────────────────┼───────────────────────────────────────────┤
│ client.trail@        │ Laura Vidal, trail                        │
├──────────────────────┼───────────────────────────────────────────┤
│ athlete@             │ Álex Moreno, deportista sin entrenador    │
└──────────────────────┴───────────────────────────────────────────┘

- El equipo entra en http://localhost:5002/admin y los deportistas en la app (Expo).
- En producción no se ejecuta (falla con un error); en staging sí, con APP_ENV=staging.

2. App móvil / web (Expo)

cd mobile
npm install                              # solo la primera vez
npx expo start --web --port 8081 --clear

┌──────────────────────────────────┬─────────────────────────────────────────────────────────┐
│                                  │                      Cómo abrirla                       │
├──────────────────────────────────┼─────────────────────────────────────────────────────────┤
│ Web                              │ http://localhost:8081                                   │
├──────────────────────────────────┼─────────────────────────────────────────────────────────┤
│ Móvil (dispositivo real)         │ En la misma terminal de Expo, escanea el QR con Expo Go │
├──────────────────────────────────┼─────────────────────────────────────────────────────────┤
│ Simulador iOS / emulador Android │ Pulsa i o a en la terminal de Expo                      │
└──────────────────────────────────┴─────────────────────────────────────────────────────────┘

La app se conecta sola al backend en el puerto 5002, según dónde se ejecute (mobile/src/api/base-url.ts):
- Web y simulador iOS: localhost:5002
- Emulador Android: 10.0.2.2:5002
- Dispositivo real: la IP de tu Mac en la red local, puerto 5002. El móvil y el Mac tienen que estar en la misma red.

Para apuntar a otro servidor, define EXPO_PUBLIC_API_BASE=http://… antes de expo start.

Si Metro ya estaba arrancado y cambias de rama o de código, reinícialo con --clear. Si no, puede servir código antiguo o una pantalla en blanco.

3. Manual de usuario y capturas

El manual está en docs/manual/ (cliente, entrenador y staff). Sus capturas se generan solas, nunca a mano:

tools/screenshots/run.sh                       # exporta la web, la sirve, crea las cuentas de demo y captura todo
tools/screenshots/run.sh --only cliente-hoy    # solo algunas pantallas (nombres de screens.json)
SKIP_EXPORT=1 tools/screenshots/run.sh         # reutiliza mobile/dist si no has tocado la app

- Requisitos: backend en marcha (bin/dev up -d) con el seed de desarrollo (bin/dev exec web bin/rails db:seed). La primera vez instala Playwright y Chromium.
- Qué hace: npx expo export --platform web, sirve mobile/dist en el puerto 8090, crea por la API las cuentas manual.cliente@nutriforma.dev (con perfil, planes y pesajes), manual.nuevo@nutriforma.dev (sin perfil, para el formulario inicial) y las de la plataforma del entrenador (entrenadora, asistente, cliente vinculado e invitaciones; lista en tools/screenshots/README.md), entra con ellas y con el admin, y guarda cada pantalla en escritorio (1440×900) y móvil (390×844) en docs/manual/img/.
- La lista de pantallas es tools/screenshots/screens.json (nombre → ruta). Al final comprueba que cada imagen que enseña el manual existe y que no quedan imágenes sueltas.
- Cada ticket con interfaz añade sus pantallas a screens.json, actualiza su capítulo y vuelve a lanzar el comando. Detalle en tools/screenshots/README.md.

4. Factoría de software (piloto automático)

`bin/factory` coge los tickets de `factory/queue.txt` en orden y, por cada uno, lanza sesiones de Claude sin supervisión: build (spec → plan → código → tests → PR), una review independiente que corrige lo que bloquea, y la puerta de CI. Si todo pasa, el script mergea a `develop` y sigue con el siguiente.

bin/factory --dry-run          # ver la cola y qué ticket va después
bin/factory --max 1            # un solo ticket
bin/factory --only NUTRI-024   # un ticket concreto
bin/factory                    # hasta vaciar la cola o hasta que salte un corte
touch .factory/STOP            # parar al terminar el ticket en curso

- Requisitos: `gh` autenticado, Docker en marcha (`bin/dev up -d`) y el árbol de trabajo limpio. Si hay una rama del ticket ya empezada, la factoría continúa sobre ella.
- Cortes: para tras 2 fallos seguidos. Cada sesión tiene un límite de gasto (`FACTORY_BUDGET_USD`, 40 por defecto) y un tiempo máximo (`FACTORY_TIMEOUT_SECS`, 3 h). Si CI falla, hay como mucho 2 intentos de arreglo (`FACTORY_MAX_FIXES`).
- Un ticket fallido se queda como PR en borrador con un comentario que explica por qué. El trabajo sin commitear se guarda en un `git stash` con nombre y se saltan los tickets que dependan de él.
- Un ticket aparcado (necesita credenciales o un cambio destructivo de BD) se apunta en `.factory/parked`. Para reintentarlo, borra su línea de ese fichero.
- Puerta de merge: **CI local** (`factory/ci-local.sh`), las mismas comprobaciones que `.github/workflows/` (backend, mobile, manual y e2e con Playwright contra un servidor desechable en `:5003` con su base `nutriforma_e2e`). El merge no depende de GitHub Actions (decisión del propietario, 2026-12-18). Se puede lanzar a mano: `bash factory/ci-local.sh` (`CI_LOCAL_ALL=1` para todo, `CI_LOCAL_ONLY=e2e` para una sola).
- Modelo de cada sesión: `factory/models.conf` (etapa y ticket → `opus` o `sonnet`). La review y los arreglos van siempre en Opus; la implementación en Sonnet salvo los tickets difíciles.
- Permisos de las sesiones: `factory/settings.json`. No pueden mergear, ni hacer push a `develop` ni a `main`, ni force-push, ni ejecutar operaciones destructivas de BD.
- Registro: `.factory/runs/<ticket>/` (salida de cada sesión y ficheros de resultado) y `.factory/scoreboard.tsv`. Las decisiones que no estaban documentadas van a `AUTOPILOT.md`.

5. Ramas y releases

- `develop`: rama de trabajo. Los PR de cada ticket (también los de la factoría) se mergean aquí
- `main`: solo releases, un commit por versión («Release v1.0.0», «Release v1.1.0»…). Es lo que despliega la demo

Sacar una versión:

```bash
gh pr create --base main --head develop --title "Release v1.1.0"   # PR de develop a main
# Se mergea con «Squash and merge», dejando «Release v1.1.0» como título del commit
git fetch origin && git tag v1.1.0 origin/main && git push origin v1.1.0
git checkout develop && git merge origin/main -m "chore: merge release v1.1.0 back into develop" && git push
```

El último paso (traer `main` de vuelta a `develop`) no cambia ningún fichero, pero es necesario: sin él, el siguiente PR de release volvería a enseñar todos los commits anteriores y daría conflictos.
