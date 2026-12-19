# Stack tecnológico — Nutriforma

**Versión 1.0 — decisión de stack para el MVP 1**
Documento interno · técnico

Este documento cierra el stack de desarrollo. A partir de aquí, el esquema de BD (`02-datos/`) y el contrato de API (`03-api/`) se aterrizan a esta tecnología concreta.

## Contexto que condiciona la decisión

- Equipo pequeño (1-2 desarrolladores). El fundador es **experto en Rails**; prioriza robustez y "pilas incluidas" sobre un ecosistema desacoplado.
- El **móvil es el producto core** (uso diario: check-in, plan del día, notificación semanal). Una versión web es opcional / posterior.
- El **motor de reglas** del MVP 1 es determinista (fórmulas y condicionales), no ML. Vive en el backend.
- El roadmap prevé **chat IA con la API de Claude en el MVP 3** (no ML propio) y un **panel de entrenador B2B en el MVP 4**.
- Presupuesto ajustado; prioridad en velocidad de validación del MVP sin rehacer al escalar.

## Stack elegido

| Capa | Elección | Por qué |
|---|---|---|
| **Backend** | **Rails 8 (modo API)** + Ruby | Esquema claramente relacional → Active Record 1:1. CRUD, migraciones, validaciones y API REST vienen en la caja. El fundador es experto: máxima velocidad. |
| **Base de datos** | **PostgreSQL** | UUID nativo, JSONB (campo `medidas`, `extras` del check-in), CTEs para las series de `/progreso`. Soporte de primera en Rails. |
| **ORM** | Active Record | Nativo de Rails; el esquema de `esquema-bd.md` se traduce directo a migraciones y modelos. |
| **App móvil** | **Expo / React Native (TypeScript)** | App nativa real en stores, mejor UX diaria. Exporta a web (react-native-web) → la versión web sale casi gratis si se necesita. |
| **Jobs / async** | **Sidekiq + Redis** | El estándar más maduro de Rails para regenerar planes, generar PDF y programar recordatorios de check-in. Robusto y probado a escala. Desde NUTRI-039 los jobs seguros de repetir (`RegenerateWeeklyPlansJob`, `PlanExportJob`, `PlanExportSweepJob`) reintentan 5 veces con espera creciente (concern `BoundedRetries`) y, agotados, informan a Sentry sin un segundo ciclo de reintentos de Sidekiq. Tareas programadas con `sidekiq-cron` (`config/initializers/sidekiq_cron.rb`); la limpieza de exportaciones corre cada día a las 04:00 (Europe/Madrid). |
| **Auth** | **JWT emitido por Rails** (`devise` + `devise-jwt`, o `Rails 8 authentication` + JWT) | Cumple el contrato `Authorization: Bearer <token>` tal cual. Sin dependencia de terceros de pago. |
| **Almacenamiento de ficheros** | **Active Storage** (fotos de progreso, PDFs) sobre S3 / almacenamiento compatible | Nativo de Rails; `foto_url` y los PDF se resuelven con URLs firmadas. |
| **PDF** | **Prawn** + `prawn-table` (Ruby puro; Barlow TTF, licencia OFL) | Decidido en NUTRI-039 frente a Grover: Chromium + Node suman ~1 GB a una imagen de ~976 MB, complican la CI y ponen un navegador por exportación en un único VPS. A cambio, la maquetación se escribe a mano en Ruby. Ver `context/decisions/plan-pdf-with-prawn.md`. Para `GET /v1/plans/pdf` y la exportación del panel. |
| **Pagos** | **Stripe** (gema oficial) | Modelo freemium (Free / PRO 19,99 € / ELITE 29,99 €). Ver nota sobre comisiones. |
| **Admin (web)** | Panel propio **`Backoffice::`** + **Tailwind**, en Rails/ERB | Catálogos, suscripciones, soporte y revisión de contenido IA, y el panel del entrenador (`/admin/panel`, NUTRI-073). Se evaluó Avo y se descartó (ver `context/decisions/backoffice-erb-propio.md`). Es el único frontend en ERB; la app Expo es solo del deportista. |
| **IA (MVP 3)** | **API de Claude** vía gema `anthropic` | Chat de coaching + generación/enriquecimiento de catálogo con revisión humana. |
| **Contenedores** | **Docker** + `docker-compose` (dev) | Entorno reproducible (app + Postgres + Redis) desde el día 1. Rails 8 genera el `Dockerfile` de producción. |
| **Tests** | **RSpec** + FactoryBot + SimpleCov + Shoulda | Unitarios, de integración y de regresión. El motor de reglas (POROs) se testea exhaustivamente sin BD. |
| **CI/CD** | **GitHub Actions** + **Kamal** (deploy Docker) | Lint + tests + seguridad en cada push; despliegue automatizado a VPS. |
| **Hosting** | **VPS** (p. ej. Hetzner) vía Kamal | Control total, sin lock-in, muy barato al escalar. Docker nativo. |
| **Monitorización** | **Sentry** (errores) + APM + logs estructurados + health checks | Visibilidad desde el primer deploy. |

## Decisiones razonadas

### Por qué Rails y no Node.js

La recomendación inicial de investigación fue Node/Fastify por "TypeScript de punta a punta". Se descarta a propósito: para un equipo de 1-2 personas donde el fundador es experto en Rails, la productividad en el lenguaje conocido pesa más que compartir tipos entre app y backend. Node exige ensamblar router + validación + ORM + auth + migraciones a mano; Rails los trae incluidos. Este proyecto —esquema relacional, CRUD, motor de reglas como lógica de negocio pura— es un caso ideal para Rails, no una concesión.

### Por qué NO Python (de momento)

El motor de reglas del MVP 1 es determinista: fórmulas de calorías/macros y condicionales. Ruby lo cubre perfectamente como service object / PORO testeable. Python solo se justificaría con ML propio (modelos entrenados sobre el histórico), que **no** está en el roadmap: el MVP 3 es chat IA con la API de Claude, consumible desde Ruby. Si algún día hiciera falta ML, sería un microservicio aislado, no ahora. **Añadir Python hoy = segundo runtime, segundo deploy, cero beneficio.**

### Por qué Expo/React Native para el móvil y no Hotwire Native

El móvil es el producto core y se usa a diario, así que merece ser nativo (push nativas, offline, presencia en la home). Hotwire Native brilla cuando la web es el producto y el móvil es un extra —lo contrario de este caso—. El "coste" de un segundo lenguaje (TypeScript) ya se asumió al elegir Rails sobre Node; Expo simplemente pone ese TS donde aporta: la UI móvil. Además, Expo exporta a web, así que la versión web opcional se obtiene con el mismo código sin comprometerse ahora.

**Plan B:** si 1-2 devs no dan abasto con dos stacks, Rails + Hotwire Native (web envuelta en carcasa nativa) es el repliegue: un solo lenguaje, un solo repo. No es la elección de entrada, pero está ahí.

### El motor de reglas, desacoplado del framework

Se implementa como **service objects / POROs puros** (`perfil → plan`, `check-in → ajuste`), sin dependencias de Rails, testeables de forma aislada. En el MVP 3, el chat IA se añade como otra capa que llama a la gema `anthropic` sin tocar el motor. Ver `05-reglas/motor-reglas.md`.

### IA generativa de catálogo (MVP 3)

Además del chat coach, la IA (API de Claude, gema `anthropic`) se usará como **herramienta interna del admin** para escalar los catálogos, siempre con **revisión humana antes de publicar**:

- **Generar recetas y ejercicios nuevos** a partir de un prompt (deporte, objetivo, restricciones), para poblar el catálogo más rápido. El resultado entra en estado *borrador* y un experto lo aprueba.
- **Enriquecer datos**: calcular macros/etiquetas/alérgenos de una receta desde sus ingredientes, o clasificar un ejercicio por patrón/material/nivel.

- **Imágenes de recetas y ejercicios** con look & feel consistente. Cada `RECETA`/`EJERCICIO` lleva `imagen_url` a una imagen generada por IA siguiendo una **plantilla de marca** (estilo, encuadre, paleta, fondo comunes) para que todo el catálogo se vea coherente. Se generan en el admin, se revisan y se almacenan en Active Storage.

**Fuera de alcance (descartado por seguridad):** generación libre de recetas/ejercicios *bajo demanda del usuario final* sin revisión — implicaría riesgo de alérgenos, macros erróneos o ejercicios contraindicados por lesión. La app del usuario siempre consume el **catálogo curado**.

**Nota técnica sobre imágenes:** la API de Claude genera texto, **no imágenes**. La generación de imágenes requiere un modelo específico de texto-a-imagen (proveedor a decidir en el MVP 3). El "look & feel por plantilla" se logra con un *prompt base de marca* fijo + parámetros por ítem, y/o post-proceso (marco/overlay) al guardar. Las directrices visuales de esa plantilla viven en `08-diseno/`.

Trazabilidad: el contenido generado por IA se marca en la BD (`origen_ia`, `estado`) para distinguirlo del curado manualmente. Ver `02-datos/esquema-bd.md`. Se prepara el modelo de datos desde ahora, pero la capacidad se activa en el MVP 3.

## Ingeniería y calidad

Decisiones transversales para que el proyecto sea escalable, mantenible y "digno de presentar" desde el inicio.

### Arquitectura (SOLID, con mesura)

- **Controladores finos**: solo orquestan; nada de lógica de negocio.
- **Service objects** para casos de uso (`GenerarPlanEntreno`, `ProcesarCheckin`, `SustituirComida`…).
- **Dominio en POROs puros**: el motor de reglas (`05-reglas/`) no depende de Rails ni de Active Record → testeable en aislamiento y portable.
- **Query objects** para consultas complejas (series de `/progreso`, historial).
- **Serializers** para las respuestas de la API (contrato estable, ver `03-api/`).
- SOLID aplicado con criterio, sin sobre-ingeniería: se introduce una abstracción cuando hay un motivo real, no por defecto.

### Contenedores

- `Dockerfile` de producción (generado por Rails 8) + `docker-compose.yml` de desarrollo con app + Postgres + Redis. Onboarding = `docker compose up`.

### Tests (obligatorios, no opcionales)

- **RSpec** + **FactoryBot** (fixtures) + **SimpleCov** (cobertura) + **Shoulda Matchers**.
- **Unitarios**: modelos, service objects y, sobre todo, el motor de reglas (cobertura exhaustiva de R1–R11 y de las fórmulas).
- **De integración/request**: los endpoints del contrato de API.
- **De regresión**: cada bug corregido añade su test que reproduce el fallo.
- Objetivo de cobertura razonable y verificado en CI (no un número por vanidad).

### CI/CD

- **GitHub Actions** en cada push/PR: RuboCop (lint), Brakeman (seguridad), `bundle audit` (dependencias), y toda la suite RSpec. El merge exige verde.
- **Kamal** para el despliegue: build de la imagen Docker y deploy a VPS con zero-downtime. Entornos de *staging* y *producción*.

### Monitorización (desde el primer deploy)

- **Sentry** para captura de errores (backend y app).
- **APM** de rendimiento (peticiones lentas, N+1) y **logs estructurados** (JSON).
- **Health checks** (`/up` de Rails 8) para el orquestador y los uptime checks.

### Calidad de repositorio

- **RuboCop** con configuración consensuada; **Brakeman** en CI.
- README con arranque en un comando, estructura de carpetas documentada y convenciones (esta misma doc + `CLAUDE.md`).
- Conventional Commits (ver `CLAUDE.md`).

## Nota sobre comisiones de pago (impacta la estrategia móvil)

Con PRO a 19,99 €/mes:

- **Stripe (checkout web):** ~1,5 % + 0,25 € por transacción europea ≈ **0,55–0,70 €** (≈3 %).
- **IAP de App Store / Play Store:** ~15 % (Small Business Program) ≈ **~3,00 €** (+1 % si se usa RevenueCat).

A 1.000 suscriptores PRO, la diferencia es del orden de **~31.000 €/año**. Recomendación: **cobrar por web con Stripe** (alta y pago fuera de las stores, legítimo), y solo añadir IAP nativo con RevenueCat más adelante si mejora la conversión —sin rehacer nada—. En la UE, el DMA permite enlaces de compra externa con comisión reducida. Revisar reglas de Apple antes de publicar en App Store.

## Coste de infraestructura estimado

| Escenario | Coste mensual aproximado |
|---|---|
| MVP (<100 usuarios) | ~5–15 € (VPS Hetzner con app + Postgres + Redis vía Kamal/Docker; Sentry en plan gratuito) |
| ~1.000 usuarios | ~40–70 € (VPS mayor + backups) + comisiones de pago (~3 % del revenue) |

Muy por debajo del margen de un puñado de suscriptores PRO. El VPS con Kamal es más barato que un PaaS al escalar, a cambio de algo más de operación (mitigada por Docker + monitorización). El coste de la IA del MVP 3 (Claude Haiku para chat de coaching) es del orden de céntimos por usuario/mes.

## Riesgos y mitigaciones

- **Dos stacks (Ruby + TypeScript):** el precio de tener móvil nativo. Mitigación: plan B Hotwire Native; el contrato de API desacopla ambos lados.
- **Redis como pieza extra a mantener:** aceptado a cambio de la madurez de Sidekiq. Alternativa si se quiere minimizar dependencias: Solid Queue (jobs sobre Postgres, nativo de Rails 8).
- **PDF sin navegador:** se eligió Prawn (NUTRI-039) para no meter Chromium en el contenedor; el coste es maquetar a mano. `prawn` 2.4 queda fijado por `bigdecimal`/`ttfunk` (Prawn 2.5 no encaja con `bigdecimal` 4).
- **Reglas de Apple sobre pago web:** en movimiento (DMA/litigios). Riesgo bajo para lanzamiento en España/UE; RevenueCat es el plan B previsto.
- **Operación del VPS (Kamal):** más ops que un PaaS (backups, actualizaciones, seguridad del host). Mitigado por Docker + monitorización + health checks; si el equipo prefiere cero-ops, un PaaS (Render/Fly) es el repliegue con el mismo `Dockerfile`.
- **Sobre-ingeniería:** el riesgo opuesto a no tener arquitectura. Regla: introducir patrones (service objects, query objects) cuando resuelven un problema real del MVP, no de forma preventiva.
