# Nutriforma Coach

Plataforma para entrenadores personales de cualquier deporte: planificador de entrenamiento y de dieta, bloques reutilizables, generación con IA revisada por el entrenador y una app para que el deportista siga su plan y haga su check-in semanal.

Trabajo Final de Máster del **Máster en Desarrollo con IA** (BIG School).

| Entrega | Enlace |
|---|---|
| Panel del entrenador | <https://nutriforma-coach-api.onrender.com/admin> · usuario `coach@demo.nutriforma.dev` |
| App del deportista (web) | <https://nutriforma-coach-app.onrender.com> · usuario `athlete@demo.nutriforma.dev` |
| Contraseña de la demo | `demopass123` (la misma para todas las cuentas de demo) |
| Slides | [docs/tfm/nutriforma-coach-tfm.pdf](docs/tfm/nutriforma-coach-tfm.pdf) |
| Vídeo | <https://youtu.be/1ulS3C65UhU> (7 min 31 s) |

> La demo está en el plan gratuito de Render: tras 15 minutos sin uso se duerme y la primera carga tarda cerca de un minuto. Si la app no deja entrar a la primera, abre antes el panel y espera a que cargue. Más cuentas de demo en [README.dev.md](README.dev.md).

![Calendario semanal del entrenador](docs/manual/img/entrenador-calendario-semana-desktop.png)

<p>
  <img src="docs/manual/img/cliente-hoy-mobile.png" alt="Pantalla Hoy de la app del deportista" width="240">
  <img src="docs/manual/img/cliente-entreno-mobile.png" alt="Sesión de entrenamiento en la app" width="240">
  <img src="docs/manual/img/cliente-progreso-mobile.png" alt="Progreso del deportista" width="240">
</p>

## Índice

1. [Descripción general](#descripción-general)
2. [Funcionalidades principales](#funcionalidades-principales)
3. [Stack tecnológico](#stack-tecnológico)
4. [Arquitectura](#arquitectura)
5. [Estructura del proyecto](#estructura-del-proyecto)
6. [Instalación y ejecución](#instalación-y-ejecución)
7. [Tests y calidad](#tests-y-calidad)
8. [Despliegue](#despliegue)
9. [Desarrollo con IA](#desarrollo-con-ia)
10. [Documentación](#documentación)

## Descripción general

Un entrenador que lleva a veinte clientes repite el mismo trabajo cada semana: montar sesiones ejercicio por ejercicio, copiar dietas, revisar cómo le ha ido a cada uno. Nutriforma le quita ese trabajo repetido sin quitarle el control.

Hay tres tipos de usuario y dos interfaces:

| Actor | Quién es | Dónde trabaja |
|---|---|---|
| **Entrenador** y su equipo | El profesional, el centro o el club que prepara los planes | Panel web en `/admin/panel` |
| **Deportista** | Quien sigue el plan de entreno y comidas | App Expo (iOS, Android y web) |
| **Staff** | Equipo interno: catálogo global, soporte y organizaciones | Panel interno en `/admin` |

El deportista también puede usar la app sin entrenador: un motor de reglas genera su plan a partir de su perfil y lo ajusta con cada check-in.

## Funcionalidades principales

**Para el entrenador**

- **Calendario de planificación** por cliente, con vistas de semana y mes, arrastrar y soltar, y deshacer basado en un registro de operaciones.
- **Bloques reutilizables**: una sesión, un día de comidas, una semana o un programa entero se guardan una vez y se aplican a cualquier cliente y fecha.
- **Generación con IA**: ejercicios, recetas, sesiones, días de dieta y programas a partir de un brief. El resultado es siempre un borrador que el entrenador revisa antes de usarlo.
- **Imágenes** de recetas y ejercicios generadas con un estilo configurable por organización.
- **Revisión de check-ins**, mensajes con el cliente, avisos y resumen diario por email.
- **Organizaciones con roles** (propietario, entrenador, asistente), invitaciones a miembros y a clientes.
- **Exportación del plan a PDF**.

**Para el deportista**

- Pantalla **Hoy** con el entreno y las comidas del día, y marcado de lo cumplido.
- **Check-in semanal** que ajusta calorías, macros, volumen e intensidad.
- **Sustituciones** de ejercicios y comidas, registro de lesiones y horarios de comida.
- **Progreso**: medidas, racha y objetivo con fecha.

**Transversales**

- Motor de reglas propio para calorías, macros, fases, generación de planes y ajuste.
- Internacionalización completa (español por defecto) y exportación y borrado de los datos del usuario.
- Manual de usuario con capturas generadas automáticamente ([docs/manual](docs/manual/README.md)).

## Stack tecnológico

| Capa | Tecnología |
|---|---|
| Backend | Ruby 3.4, Rails 8.1 (API + panel web), PostgreSQL 16 |
| Panel web | ERB propio, Tailwind CSS, Hotwire (Turbo + Stimulus) |
| App del deportista | Expo SDK 57, React Native 0.86, React 19, TypeScript 6, Expo Router |
| Trabajos en segundo plano | Sidekiq + Redis 7, tareas periódicas con sidekiq-cron |
| Autenticación y permisos | Devise + JWT en la API, sesión en el panel, Pundit para la autorización |
| IA | API de Claude (gema `anthropic`) para texto; fal.ai u OpenAI para imágenes |
| PDF | Prawn |
| Tests | RSpec, FactoryBot, SimpleCov, Jest, Playwright |
| Calidad y seguridad | RuboCop, Brakeman, bundler-audit, ESLint, `tsc` |
| Infraestructura | Docker, GitHub Actions, Kamal, Sentry |

## Arquitectura

Un monorepo con un backend Rails y una app Expo. El backend sirve la API JSON que consume la app y, con el mismo código de negocio, el panel web del entrenador y del staff.

```mermaid
flowchart LR
  App["App Expo<br/>(deportista)"] -->|"API JSON + JWT"| Rails
  Panel["Panel web /admin<br/>(entrenador y staff)"] -->|"ERB + Hotwire"| Rails
  Rails["Rails 8"] --> PG[("PostgreSQL")]
  Rails --> Redis[("Redis")]
  Redis --> Sidekiq["Sidekiq<br/>(emails, IA, imágenes, PDF)"]
  Sidekiq --> Claude["API de Claude"]
  Sidekiq --> Img["fal.ai / OpenAI"]
```

El backend separa las responsabilidades en capas, cada una en su carpeta de `backend/app/`:

| Capa | Qué contiene |
|---|---|
| `domain/` | Lógica pura en Ruby, sin Active Record: motor de reglas (calorías, macros, fases, ajuste), calendario, bloques y líneas rojas de la IA |
| `services/` | Casos de uso, uno por acción (`ProcessCheckin`, `GenerateTrainingPlan`, `InviteClient`…) |
| `queries/` | Consultas de lectura complejas |
| `policies/` | Autorización con Pundit, por rol y organización |
| `serializers/` y `presenters/` | Forma de los datos para la API y para las vistas |
| `forms/` | Validación de entradas que no corresponden a un modelo |
| `controllers/` | Finos: autorizan, llaman a un servicio y responden |
| `jobs/` | Trabajo asíncrono e idempotente |

Tres decisiones que condicionan el resto:

- **La IA entra por un adaptador.** `Ai::Client` tiene una implementación real (`AnthropicClient`) y una falsa (`FakeClient`), igual que los proveedores de imágenes. El proyecto arranca y pasa sus tests sin ninguna clave de API.
- **La salida de la IA se valida antes de guardarse.** Se comprueba contra un esquema, solo puede usar ejercicios y alimentos del catálogo, y pasa por unas líneas rojas clínicas (`Ai::RedLines`) que rechazan diagnósticos o promesas de tratamiento. Cada generación registra su consumo y respeta una cuota por organización.
- **La lógica clínica tiene una sola fuente de verdad** en `domain/rules`, compartida por el motor del deportista y por el panel del entrenador.

Las decisiones técnicas están escritas una a una en [context/decisions](context/decisions/) y los tropiezos conocidos en [context/gotchas](context/gotchas/).

## Estructura del proyecto

```
backend/                Rails 8: API, panel web y trabajos
  app/
    domain/             lógica pura (reglas, calendario, bloques, IA)
    services/           casos de uso
    queries/            lecturas complejas
    policies/           autorización (Pundit)
    serializers/        JSON de la API
    presenters/         datos para las vistas
    controllers/        API y panel /admin
    jobs/  mailers/  models/  views/
  config/               rutas, locales, deploy.yml (Kamal)
  spec/                 tests RSpec
mobile/                 app Expo del deportista
  src/
    app/                pantallas (Expo Router)
    features/           un módulo por funcionalidad (hoy, plan, checkin, progress…)
    api/  auth/  components/  hooks/  i18n/  lib/
docs/                   producto, datos, API, stack, reglas, diseño y manual de usuario
context/                memoria de arquitectura: decisiones, gotchas, servicios
tasks/                  backlog; los tickets terminados en tasks/done/
novaspec/               comandos y plantillas del flujo ticket → PR
factory/                agentes, prompts y CI local de la factoría de software
tools/
  e2e/                  tests de extremo a extremo (Playwright)
  screenshots/          generador de las capturas del manual
bin/dev                 entorno de desarrollo en Docker
bin/factory             factoría: procesa la cola de tickets sin supervisión
.github/workflows/      CI de backend, móvil, e2e y manual, y despliegue
```

## Instalación y ejecución

Requisitos: Docker y Node.js.

**1. Backend y panel web**

```bash
bin/dev up -d                           # Rails, Postgres, Redis y Sidekiq
bin/dev exec web bin/rails db:prepare   # crea la base de datos (solo la primera vez)
bin/dev exec web bin/rails db:seed      # admin de desarrollo y catálogo base
bin/dev exec web bin/rails demo:seed    # opcional: organización de demo con equipo y clientes
```

La API queda en `http://localhost:5002` y el panel en `http://localhost:5002/admin`.

**2. App del deportista**

```bash
cd mobile
npm install
npx expo start --web --port 8081
```

Se abre en `http://localhost:8081`. Para el móvil, escanea el QR con Expo Go.

**Claves opcionales.** `ANTHROPIC_API_KEY`, `FAL_KEY` y `OPENAI_API_KEY` activan la IA y las imágenes reales. Sin ellas se usan los proveedores de prueba y todo funciona en local.

Las cuentas de desarrollo y de demo, los emails en local y el resto de comandos están en [README.dev.md](README.dev.md).

## Tests y calidad

```bash
bin/dev exec web bundle exec rspec       # backend
cd mobile && npm test                    # app
cd mobile && npm run typecheck && npm run lint
bash factory/ci-local.sh                 # las mismas comprobaciones que el CI, en local
```

- Backend: 399 ficheros de spec con RSpec y FactoryBot; SimpleCov mide la cobertura.
- App: 121 ficheros de test con Jest.
- Extremo a extremo: Playwright contra un servidor desechable con su propia base de datos.
- En cada PR, GitHub Actions ejecuta las comprobaciones de la parte que cambia: RuboCop, Brakeman, bundler-audit y RSpec en el backend; `tsc`, ESLint y Jest en la app; y los e2e cuando cambia cualquiera de las dos.

## Despliegue

Hay dos caminos, y el segundo no cambia el primero:

- **Producción, con Kamal** sobre un VPS con Docker (preparado, todavía sin ejecutar). Publica la API y el panel en un host y la web de Expo en otro, con HTTPS de Let's Encrypt, Postgres y Redis como accesorios. Se lanza a mano desde el workflow `Deploy` de GitHub Actions. Secretos y pasos en [docs/04-stack/despliegue.md](docs/04-stack/despliegue.md).
- **Demo gratuita, en Render y Neon** (desplegada, enlaces al inicio de este documento), descrita en [`render.yaml`](render.yaml): la API y el panel en un servicio web Docker con Sidekiq dentro de Puma, la app del deportista como sitio estático (export web de Expo), Redis en Render Key Value y Postgres en Neon. El backend entra en ese modo de un solo proceso con variables de entorno. Al ser el plan gratuito, se duerme a los 15 minutos sin uso y tarda cerca de un minuto en despertar. Pasos y límites en [docs/04-stack/despliegue-render.md](docs/04-stack/despliegue-render.md).

## Desarrollo con IA

El proyecto se ha construido con agentes de IA dentro de un proceso con puntos de control.

- **Desarrollo guiado por especificación con [nova-spec](https://github.com/adansuku/nova-spec)**, un framework propio y publicado en npm. Cada ticket recorre los mismos pasos: especificación, plan, implementación por tareas, review y cierre con PR. Los tickets están en [tasks](tasks/README.md).
- **Memoria de arquitectura** en `context/`: cada decisión y cada gotcha es un fichero que el agente carga solo cuando el ticket lo necesita.
- **Factoría de software** (`bin/factory`): toma los tickets de una cola y, por cada uno, lanza una sesión que implementa, una review independiente y la puerta de CI. Solo el script mergea, y nunca sin el CI en verde. Las sesiones delegan en agentes especializados (backend, interfaz, tests, despliegue y documentación) y tienen límite de gasto y de tiempo.
- **Guardarraíles**: las sesiones no pueden mergear, hacer push a `develop` o a `main` ni ejecutar cambios destructivos en la base de datos. Lo que necesita credenciales externas se aparca en vez de forzarse.

## Documentación

- [docs/README.md](docs/README.md): mapa de la documentación de producto y técnica.
- [docs/manual](docs/manual/README.md): manual de usuario para cliente, entrenador y staff.
- [docs/03-api/contrato-api.md](docs/03-api/contrato-api.md): contrato de la API.
- [docs/02-datos/esquema-bd.md](docs/02-datos/esquema-bd.md): modelo de datos.
- [README.dev.md](README.dev.md): guía de desarrollo.
