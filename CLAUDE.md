# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Seguridad de la base de datos (regla crítica)

- **Nunca borrar datos ni ejecutar cambios destructivos en la base de datos sin que el usuario lo indique explícitamente.** Esto incluye: `DROP`/`TRUNCATE`, `DELETE` masivos, borrar tablas o columnas, `rails db:drop`/`db:reset`/`db:schema:load`, migraciones que eliminen o renombren columnas/tablas con datos, o cualquier operación que pueda romper o perder datos.
- Ante una necesidad así, **proponerlo y esperar autorización**. Preferir siempre migraciones aditivas y reversibles; si un cambio es potencialmente destructivo, avisar del riesgo antes de tocar nada.

## Objetivo del producto y manual de usuario

- **Objetivo final (decidido el 2026-12-16):** herramienta premium para entrenadores de cualquier deporte, con planificador de entreno y dieta, bloques reutilizables, IA e imágenes de pago con estilo configurable. Visión y decisiones en `docs/11-plataforma-entrenador/vision.md`.
- **Dónde vive cada interfaz (decidido el 2026-12-17):** el entrenador, el centro y su equipo gestionan a sus clientes desde la **web `/admin`**: el backoffice ERB + Tailwind + Hotwire, compartido con el staff, con el menú según el rol, escritorio primero y adaptado a móvil. La **app Expo es solo del deportista**: marcar entrenos y comidas, check-in, avisos y mensajes. No se construyen pantallas del entrenador en `mobile/`.
- **Manual de usuario** (`docs/manual/`, entrenador, cliente y staff, con capturas automáticas de `tools/screenshots/`): lo pidió el propietario y se actualiza con cada ticket que tenga interfaz, sin preguntar: se añaden sus pantallas a `tools/screenshots/screens.json`, se regeneran con `tools/screenshots/run.sh` (las imágenes nunca se editan a mano) y se actualiza su capítulo. No es el manual interno del admin de la sección siguiente.

## Manuales internos por funcionalidad

- Al crear una funcionalidad nueva, mantener un **manual interno breve y sencillo** (en español) que explique qué hace cada parte. Si algo cambia, actualizarlo.
- **Ubicación: un menú dentro del panel de administración del backend (Avo)**, no en `docs/`. Es contenido navegable dentro del admin para consulta del equipo, no ficheros markdown sueltos.
- **Preguntar SIEMPRE antes** de crear, leer o actualizar uno de estos manuales — incluso antes de abrirlo. El usuario puede declinar para ahorrar tokens. No leer ni escribir el manual sin su confirmación en ese momento.

## Git y commits (reglas)

- **No hacer commit hasta que el usuario lo indique.** Preparar los cambios y esperar su aviso para commitear.
- **Una vez autorizado el commit, sí se puede hacer push** sin pedir permiso de nuevo (el visto bueno al commit incluye publicarlo).
- Usar **Conventional Commits** (`feat:`, `fix:`, `docs:`, `refactor:`, `chore:`, `test:`…), con el mensaje **en inglés**.
- **Agrupar los commits por funcionalidad o parte de la app**, de forma lógica y coherente. Es la guía por defecto, no una regla estricta: si unos cambios llegaron juntos y forman una unidad conceptual, **déjalos en un mismo commit** aunque toquen varias áreas. No fragmentar a la fuerza ni separar hunks de un mismo archivo solo por cumplir la norma.

## Factoría (`bin/factory`) — excepción acotada a las reglas de commit

- Las sesiones lanzadas por `bin/factory` (variable de entorno `FACTORY_RUN=1`) tienen **autorización permanente del propietario** para hacer commit, push y abrir el PR del ticket que se les asigna, sin pedir confirmación. Es la indicación explícita que exige la regla de «no commitear hasta que lo indique».
- **El merge a `develop` lo hace solo el script**, tras la review independiente y el CI en verde. Ninguna sesión hace `gh pr merge`, push a `develop` o a `main` ni force-push.
- Sin humano delante: donde un comando diga «preguntar» o «esperar confirmación», se elige la opción recomendada y la decisión se anota en `AUTOPILOT.md`. Lo que necesite credenciales externas o un cambio destructivo de BD se **aparca**, no se fuerza.
- Los manuales internos no se tocan salvo en NUTRI-040.
- La sesión de cada ticket actúa como **orquestador** y delega en agentes especializados (`factory/agents/`: backend, UI, tests, despliegue, documentación).
- Si falta una API key o una cuenta externa, se desarrolla con adaptador + implementación falsa y se avisa (no se aparca).
- **Fuera de la factoría (sesiones interactivas) todas las reglas de commit siguen igual.** Instrucciones de la factoría en `factory/prompts/` y uso en `README.dev.md`.

## Backlog (`tasks/README.md`) — mantenerlo al día siempre

- **Al terminar un ticket** (tras `/nova-wrap`, con PR creado), en el mismo turno y sin esperar a que se pida: marcar la fila en `tasks/README.md` como `✅ hecho (PR #N)`, **mover el fichero del ticket a `tasks/done/`** (`git mv`, no borrar), y revisar si el "Orden de ejecución recomendado" / "Ruta crítica al MVP" necesitan ajustarse (dependencias que ya no bloquean, siguiente ticket sugerido).
- **Tras cualquier conversación o material nuevo que revele trabajo pendiente no cubierto** (ejemplos del socio experto, feedback de producto, bugs encontrados que abren alcance nuevo), evaluar si amerita ticket(s) nuevo(s) en `tasks/` — sin inflar el backlog con trabajo especulativo; si la referencia ya queda documentada en `docs/` como visión sin comprometer scope, decirlo explícitamente en vez de crear tickets. Preguntar al usuario cuando haya duda real sobre si algo es tarea o solo contexto.

## Estado del repositorio

El repositorio contiene el producto completo: backend Rails (`backend/`), app Expo (`mobile/`), documentación (`docs/`) y CI. El **stack está cerrado** (ver abajo). La documentación sigue siendo la fuente de verdad del producto y define las restricciones que cualquier implementación debe respetar.

**Mensajes de cara al usuario — SIEMPRE por locale (i18n):**
- Ningún texto visible para el usuario (errores de API, validaciones, textos del admin, notificaciones) se escribe hardcodeado en el código. Siempre vía **i18n** (`I18n.t`, locales en `config/locales/*.yml`).
- **Locale por defecto: español** (`es`). La estructura debe permitir añadir más idiomas sin tocar el código.
- Esto aplica también a los mensajes de gemas (devise, etc.): configurar sus locales.

**Idioma — regla clave:**
- **Todo el código en inglés**: clases, modelos, controladores, tablas, columnas, variables, métodos. Sin excepciones de dominio.
- **Los comentarios del código SIEMPRE en inglés** (incluidos los comentarios en archivos de configuración y locales).
- **La API en inglés**: rutas y JSON (`/profiles`, `subscription`, `days_per_week`…). El contrato de API y el esquema de BD en `docs/` están redactados en inglés en consecuencia.
- **Commits en inglés**: mensajes de commit (Conventional Commits).
- **Documentación de negocio/producto en español**: la narrativa de `docs/` (documento maestro, motor de reglas, microbiota, diseño…) y este `CLAUDE.md`. Los **identificadores técnicos** que aparezcan en esos docs (nombres de tablas, columnas, endpoints) van en inglés aunque el texto que los rodea esté en español.

## Diseño y UX (principio de producto)

El diseño es un diferenciador, no un extra. Toda interfaz de la app debe ser **moderna, sencilla y con un UX cuidado**, con **microanimaciones** donde aporten (transiciones, feedback, reveals) y siempre respetando `prefers-reduced-motion`. Se prioriza claridad y ejecución del usuario sobre densidad de opciones. Además del producto, se mantiene un **mockup de alta fidelidad como material de venta** (para inversores y early adopters): con identidad visual real, no un wireframe. Ver `docs/08-diseno/`.

## Stack (cerrado)

- **Backend:** Rails 8 (modo API) + PostgreSQL + Active Record.
- **App móvil:** Expo / React Native (TypeScript); exporta a web si hace falta.
- **Admin web:** panel propio en ERB + Tailwind + Hotwire (sin Avo; ver `context/decisions/backoffice-erb-propio.md`). Único frontend en ERB.
- **Async:** Sidekiq + Redis. **Auth:** JWT emitido por Rails. **Pagos:** Stripe. **PDF:** Grover/Prawn. **IA (MVP 3):** API de Claude vía gema `anthropic`.
- **Ingeniería:** Docker (+ compose en dev), RSpec + FactoryBot + SimpleCov, CI/CD con GitHub Actions + Kamal (deploy Docker a VPS), monitorización con Sentry + APM + logs estructurados desde el inicio.
- Detalle y justificación en `docs/04-stack/stack-tecnologico.md`. Hay un skill `rails-expert` disponible para el trabajo de Rails.

## Desarrollo local

- **Todo el entorno de dev corre en Docker** (Rails + Postgres + Redis) para que el servidor sea estable y no se caiga. Arranque:
  ```
  bin/dev            # levanta todo (Rails en :5002, con recarga en caliente)
  bin/dev up -d      # en segundo plano
  bin/dev down       # parar
  bin/dev logs -f web
  ```
  `bin/dev` es un atajo de `docker compose -f docker-compose.yml -f docker-compose.dev.yml`.
- **Compose por entornos:** `docker-compose.yml` (base: Postgres+Redis) + overlay `docker-compose.dev.yml` (Rails con **bind-mount**, sin rebuild al editar código; solo rebuild si cambia el `Gemfile`) o `docker-compose.prod.yml`.
- **Puerto del backend: `5002`** siempre (no el 3000). Postgres `5433`, Redis `6381` en el host (no estándar, para no colisionar con otras apps Rails locales).
- Comandos dentro del contenedor: `bin/dev exec web bin/rails …` (p. ej. `bin/dev exec web bin/rails db:seed`).
- El admin del backend está en `http://localhost:5002/admin` (seed: `admin@nutriforma.dev` / `adminpass123`).
- **Datos de prueba manuales en la BD de `development`:** si durante un ticket se crean filas puntuales vía `bin/rails runner`/consola para depurar (catálogo, planes, etc.), **limpiarlas antes de dar el ticket por cerrado** — no quedan en el PR (la BD no viaja en el diff), pero sí contaminan la app real la próxima vez que alguien la use, y el síntoma ("veo nombres raros", "no aparece el botón") es indistinguible de un bug real. Sigue la regla de la sección de seguridad de BD: proponer el borrado y esperar autorización si toca filas que no se crearon en esa misma sesión de depuración.

### Mobile (Expo)

- **Tras tocar cualquier código de `mobile/`, si hay un proceso de Expo/Metro corriendo, reiniciarlo con caché limpia antes de dar el cambio por probable/probado en el navegador o el dispositivo.** Metro no siempre recoge cambios de rama de git ni ficheros nuevos de forma fiable con el caché caliente — verlo "en blanco" o con código viejo es la causa más probable, no un bug del cambio.
  ```
  # matar el proceso de expo si está corriendo, luego:
  cd mobile && npx expo start --web --port 8081 --clear
  ```
  No asumir que el bundler ya en marcha sirve el código actual: si acabas de editar algo, reinicia primero y solo entonces pide verificación al usuario.

## Estructura del repositorio (monorepo)

```
nutriforma-coach/
├── docs/       documentación (fuente de verdad)
├── backend/    Rails 8: API + panel web /admin (ERB propio)
└── mobile/     Expo / React Native: app del deportista
```

Backend y app móvil son independientes (cada uno su stack, Dockerfile y CI) pero comparten este repo. El contrato de API (`docs/03-api/`) es la frontera entre ambos. Hoja de ruta de implementación en `docs/09-implementacion/plan-arranque.md`.

## Convenciones de ingeniería

- **Arquitectura:** controladores finos, **service objects** para casos de uso, **POROs puros** para el dominio (el motor de reglas no depende de Rails), query objects para consultas complejas, serializers para la API. SOLID **con mesura** — una abstracción cuando hay motivo real, nunca preventiva ni por postureo.
- **Tests obligatorios:** RSpec para todo código de producto. El motor de reglas se cubre exhaustivamente. Cada bug corregido añade su test de regresión. Sin tests no se da por hecha una funcionalidad.
- **Todo dockerizado**; el proyecto arranca con `docker compose up`.
- **CI en verde para mergear:** RuboCop + Brakeman + bundle audit + RSpec.
- **Calidad de repo:** estructura limpia y documentada, README con arranque en un comando. El repo debe ser presentable en todo momento.

## Estructura de la documentación

- `docs/01-producto/documento-maestro.md` — visión, alcance del MVP 1, roadmap (MVP 1-4), modelo de negocio. Empezar aquí para entender el "por qué".
- `docs/02-datos/esquema-bd.md` — modelo de datos (aterrizado a PostgreSQL/Rails), entidades, relaciones y el **panel de administración**.
- `docs/03-api/contrato-api.md` — contrato de API REST (endpoints, bodies, respuestas).
- `docs/04-stack/stack-tecnologico.md` — stack cerrado y su justificación.
- `docs/05-reglas/motor-reglas.md` — fórmulas de calorías/macros, generación de entreno y ajuste del check-in. **Propuesta con defaults, pendiente de validar por el socio experto** (checklist en §5).
- `docs/06-microbiota/enfoque-microbiota.md` — enfoque de microbiota (etiquetas + señales digestivas), acotado y con líneas rojas clínicas.
- `docs/07-decisiones/decisiones-modelado.md` — decisiones de modelado resueltas (recetas híbridas, check-in, sustituciones).
- `docs/08-diseno/diseno-y-ux.md` — directrices de diseño/UX, entregables visuales y plantilla de imágenes de catálogo.

## Arquitectura del producto (MVP 1)

Nutriforma genera y ajusta automáticamente planes de **nutrición** y **entrenamiento** personalizados para deportistas amateur, adaptándolos al tiempo, material, nivel y feedback semanal de cada usuario.

Flujo central que estructura todo el modelo de datos y la API:

1. **Perfil** — el usuario rellena el formulario inicial una vez (`PERFIL` + `LESION`).
2. **Generación** — el backend genera `PLAN_ENTRENO` (con `SESION` → `SESION_EJERCICIO` → `EJERCICIO`) y `PLAN_NUTRICION` (con `COMIDA` → `RECETA`) a partir del perfil.
3. **Check-in semanal** — el usuario envía un `CHECKIN`; el backend ejecuta el **motor de reglas**, guarda un `AJUSTE` y puede regenerar los planes de la semana siguiente.
4. **Seguimiento** — `MEDIDA` y el endpoint `/progreso` alimentan las gráficas de evolución.

Decisiones arquitectónicas clave a respetar:

- **El motor de reglas vive en el backend**, detrás de los endpoints `POST .../generar` y `POST /checkins`. El frontend no calcula calorías, macros ni volumen: pide generar o envía el check-in y recibe el resultado ya calculado. Implementarlo como **service objects / POROs puros** (sin dependencias de Rails, testeables aislados). Fórmulas y reglas en `docs/05-reglas/motor-reglas.md` — son **defaults propuestos pendientes de validar por el socio experto** (no tratarlos como cerrados).
- **`USUARIO` y `PERFIL` están separados a propósito** — la cuenta es estable; el perfil evoluciona. `ADMIN` es una entidad aparte (staff interno).
- **Recetas híbridas:** `RECETA` se compone de `ALIMENTO` (vía `RECETA_ALIMENTO`), pero el generador del MVP 1 trabaja solo a nivel receta con macros cacheados. El dato granular existe para MVP 3-4.
- **Sustituciones:** sobrescribir la fila del plan **y** registrar un evento en `SUSTITUCION` (señal de preferencia para la IA del MVP 3). No perder nunca esa señal.
- **Panel de administración web interno desde el MVP 1** (no confundir con el panel de entrenador del MVP 4): catálogos, suscripciones, soporte. Implementar con ActiveAdmin/Avo/Administrate sobre los modelos. Es lo que puebla los catálogos, que no tienen CRUD público en la API.
- **Diseñar la estructura de datos pensando en MVP 2-4 desde el inicio.** MVP 2 (Hyrox/CrossFit) solo amplía valores de `deporte`/`tipo`; MVP 3 (IA) consume el histórico de `CHECKIN`/`AJUSTE`/`SUSTITUCION`; MVP 4 (panel de entrenador) amplía el rol de `ADMIN` sobre las mismas tablas.
- **Microbiota:** enfoque acotado (etiquetas + señales digestivas del check-in) con **líneas rojas clínicas permanentes** (no diagnosticar, no low-FODMAP autoadministrado, no interpretar tests). Ver `docs/06-microbiota/`.
- **IA generativa de catálogo (MVP 3, no MVP 1):** IA para generar/enriquecer recetas y ejercicios y sus **imágenes** (plantilla de marca), **como herramienta interna del admin con revisión humana**. Nunca generación libre para el usuario final. El contenido IA entra como `borrador`/`origen_ia` y solo el `publicado` llega al generador. La API de Claude no genera imágenes: eso requiere un modelo texto-a-imagen aparte. Ver `docs/04-stack/` y `docs/08-diseno/`.

## Convenciones de la API

- JSON en peticiones y respuestas; IDs como `uuid`.
- Autenticación JWT: `Authorization: Bearer <token>` en todos los endpoints salvo `/auth/registro` y `/auth/login`.
- Errores: código HTTP estándar + cuerpo `{ "error": "mensaje" }`.

## Al implementar

El stack está cerrado y el esquema de BD y el contrato de API ya están aterrizados a Rails/PostgreSQL. Antes de escribir código, revisar `04-stack/`, `05-reglas/` y `07-decisiones/`. Lo único aún abierto son los **valores exactos del motor de reglas** (a validar con el socio experto, checklist §5 de `motor-reglas.md`): se pueden usar los defaults propuestos para arrancar, pero marcándolos como provisionales.
