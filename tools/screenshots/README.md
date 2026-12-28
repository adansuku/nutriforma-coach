# Capturas del manual de usuario

Regenera todas las imágenes de `docs/manual/img/` con Playwright (Chromium
headless) sobre la web de Expo y la web `/admin` (panel del staff y panel del
entrenador). Solo para desarrollo.

```
tools/screenshots/run.sh                        # todo
tools/screenshots/run.sh --only cliente-hoy,staff-inicio
SKIP_EXPORT=1 tools/screenshots/run.sh          # reutiliza mobile/dist
```

Requisitos: `bin/dev up -d` y `bin/dev exec web bin/rails db:seed` (admin de
desarrollo). La primera ejecución instala Playwright y Chromium.

## Qué hace `run.sh`

1. Comprueba que el backend responde en `:5002/up`.
2. `npx expo export --platform web --clear` en `mobile/` (`--clear`: Metro incrusta
   `EXPO_PUBLIC_API_BASE` y su caché no nota que cambie; sin él puede servirse una
   build hecha para otro puerto y el login falla).
3. Sirve `mobile/dist` en `:8090` con `serve.mjs`. No usa `npx expo serve`
   porque responde 404 en las rutas dinámicas (`/training/<id>`).
4. `bin/rails demo:seed` (NUTRI-065) rehace la organización de demo. Con su
   propietaria, Elena Marín (`owner@demo.nutriforma.dev`, cuenta `demoOwner`),
   se capturan las pantallas generales del panel: inicio, clientes, check-ins,
   avisos, mensajes y la lista del calendario. Las demás usan las cuentas
   `manual.*` porque necesitan un estado exacto (calendario vacío, un editor
   abierto…). `bin/rails demo:clear` borra la organización de demo.
5. `seed.mjs` crea por la API pública, sin tocar la BD a mano, las cuentas de
   demo del manual. Si ya existen, las reutiliza:
   - `manual.cliente@nutriforma.dev` (Laura Martín): perfil de **gimnasio**
     (objetivo fuerza; NUTRI-115 la cambió de trail), planes de entreno y comida,
     cuatro pesajes semanales. Un perfil que ya existía se lleva a esos campos
     (`sport`, `goal`, `secondary_goal`) con `PUT /profiles`; el backend regenera
     la semana en segundo plano y el seed espera hasta 20 s. Si el último plan
     ya no es de esta semana (`period` distinto de `current`, NUTRI-023), tiene
     sesiones que no son de gimnasio (carrera) o hoy no tiene sesión, genera uno
     nuevo para que **Hoy** enseñe un entreno de gimnasio hoy y no el aviso de
     semana terminada. Si es cliente activa de la organización (alguien aceptó a
     mano su invitación) y su vínculo tiene `engine_plans: false`, el seed lo
     activa con `PATCH …/clients/:id` (el vínculo no se toca más). La guía de una
     carrera (`cliente-carrera`) sale de otra cuenta, la deportista de `demo:seed`
     (`athlete@demo.nutriforma.dev`, running, cuenta `runner`), porque Laura ya no
     corre. Todas
     las peticiones llevan `X-Time-Zone: Europe/Madrid`, la misma zona del
     navegador de las capturas. Además marca como hecho parte
     del plan con los endpoints de `completion` (idempotentes): los primeros
     ejercicios de la sesión capturada (la deja pendiente si alguien la había
     completado, con `DELETE …/completion`), otra sesión entera (el check-in sale
     con «Has marcado 1») y las dos primeras comidas de hoy (`today_day` del plan).
   - `manual.nuevo@nutriforma.dev` (Pablo Ruiz): sin perfil, para capturar el
     formulario inicial. Antes sale el aviso médico (NUTRI-035):
     `cliente-aviso-medico` lo captura sin aceptar, `cliente-onboarding` lo acepta
     y `cliente-onboarding-error` aprovecha esa aceptación (se guarda en el
     navegador), así que con `--only` hay que pedir las tres juntas y en ese orden.
   - Plataforma del entrenador (NUTRI-043): `manual.entrenador@nutriforma.dev`
     (Marta Vidal) se registra con `role: "coach"` y es propietaria de
     «Estudio Vidal» (hasta NUTRI-115 se llamaba «Estudio Vidal Trail»: si la
     encuentra con ese nombre, la renombra con `PATCH /organizations/:id`); invita a `manual.asistente@nutriforma.dev` (Diego
     Santos), que se registra con el `invitation_token` como asistente; y deja
     una invitación pendiente como entrenador para `manual.invitado@nutriforma.dev`
     (sin cuenta) y otra como asistente para `manual.nuevo@nutriforma.dev` (con
     cuenta, nunca la acepta). Sus enlaces son las dos páginas de invitación de
     NUTRI-100. Si una invitación pendiente ha caducado (7 días), crea otra.
   - Clientes del entrenador (NUTRI-044): `manual.vinculado@nutriforma.dev`
     (Javier Torres, jugador de **pádel**) se registra con el `invitation_code` de una invitación de
     cliente de Marta Vidal (solo código) y rellena el perfil, sin planes: los
     prepara su entrenadora. Si la cuenta existe pero ya no tiene entrenador,
     acepta un código nuevo. Además quedan abiertas una invitación de cliente
     para el email de Laura Martín (la ve en «Tu entrenador», nunca la acepta:
     sus planes siguen siendo automáticos) y otra solo con código, para la
     captura de `/join/<code>` (la más antigua que siga abierta, para que no
     cambie en cada ejecución). Las caducadas (7 días) se sustituyen.
   - Panel del entrenador (NUTRI-050): Javier Torres tiene además cuatro
     pesajes semanales, un objetivo activo (competición dentro de 16 semanas;
     si tenía el de media maratón del trail, se cambia a `competition` con
     `PATCH /profiles/goals/:id`), check-ins y una lesión de rodilla («Molestia
     al frenar y girar en pista»; sin endpoint de edición, una lesión con otra nota
     se borra y se vuelve a crear, como ya se hacía cada semana). **Inicio** solo enseña lo
     reciente (7 días), así que en cada ejecución, si hace falta, añade un
     check-in con fecha de ayer y vuelve a crear la lesión (borra la suya de
     demo y crea otra). La API no da la fecha de una lesión: el seed guarda en
     `.state.json` (`injuryCreatedOn`) el día en que la creó. Desde NUTRI-074
     no hay endpoint de Inicio en la API, así que las ventanas se comprueban en
     el seed. No le prepara planes: la captura `cliente-hoy-entrenador` enseña
     el estado «Tu entrenador prepara tu plan». La captura
     `entrenador-invitar` envía el formulario de `/admin/panel/clients/new` y
     crea una invitación solo con código cada vez; la siguiente ejecución
     revoca (archiva) todas las de solo código de la organización de demo menos
     la que usa `/join/<code>`. Va la última de `screens.json` para que las
     capturas de Inicio y Clientes de la misma ejecución no la enseñen.
   - Equipo del cliente (NUTRI-101): el seed invita a `manual.coach@nutriforma.dev`
     (Sergio Navarro) como segundo entrenador de la organización, para que la
     propietaria vea el selector de entrenador en la ficha y en «Invitar
     cliente», y asigna a Diego Santos a Javier Torres con
     `PUT /v1/organizations/:id/clients/:id/assistants/:user_id` (idempotente).
     Así el Inicio y la ficha de Diego (`entrenador-inicio-asistente`,
     `entrenador-ficha-asistente`) enseñan datos, y `entrenador-ficha-equipo`
     lista a Diego como asistente (sin formulario de añadir: ya están todos
     asignados). No hay captura del estado vacío del asistente.
   - Biblioteca y bloques de Marta Vidal (NUTRI-051), con
     `POST /v1/organizations/:id/library/exercises` y `…/blocks`. Busca cada
     cosa por nombre antes de crearla, así que no se duplica ni cambia de id:
     un ejercicio propio, «Bajada excéntrica a cajón» (deporte gimnasio; sin foto: la lista
     enseña sus iniciales; su nombre va el primero de la lista; con sus pasos,
     que enseña `cliente-ejercicio`, NUTRI-026); tres
     favoritos del catálogo («Dominadas asistidas», «Sentadilla con barra
     (intermedio)» y «Movilidad de cadera»; la estrella de los dos de carrera de
     la demo antigua se quita); las sesiones de gimnasio «Fuerza A», «Fuerza B»,
     «Movilidad» (en borrador, para que se vea la etiqueta) y «Acondicionamiento»; la
     semana «Semana base» con las cuatro (lunes, martes, jueves y sábado), y el
     programa «Bloque 4 semanas», que repite esa semana ×4. NUTRI-115 los pasó
     de trail a gimnasio **sin borrarlos**: se buscan por nombre y, si no están,
     por el anterior (`previousName`: «Carrera suave» → «Fuerza B», «Tirada
     larga» → «Acondicionamiento»), y se actualizan con `PATCH` (mismo id) cuando su
     deporte, tipo, descripción o etiquetas no coinciden. Si se cambia su
     contenido en `seed.mjs` con el bloque ya creado, solo se actualiza lo que
     compara (no las filas de ejercicios): hay que editarlo en la web.
   - Recetas y bloques de dieta de Marta Vidal (NUTRI-052), con
     `POST /v1/organizations/:id/library/recipes` y `…/blocks`, igual que los
     de entreno (se buscan por nombre): la receta propia «Avena nocturna con
     kéfir y arándanos», hecha con alimentos del catálogo y etiquetada como
     desayuno (sin foto: la lista enseña sus iniciales); la comida «Desayuno
     pre-entreno» (antes «Desayuno de tirada larga»: se renombra con `PATCH`, igual
     que las etiquetas «trail» de los días, que pasan a «entreno»); los días «Día de entreno» (cuatro franjas, objetivo de
     2 000 kcal y 140 g de proteína: se queda corto, así que se ven los avisos
     «Cerca» y «Lejos») y «Día de descanso», y la semana «Semana de dieta
     base» (entreno de lunes a viernes, descanso el fin de semana). Los días se
     comparan con sus recetas, raciones y objetivo: si alguien los editó a mano en
     el editor (en esta BD «Día de descanso» tenía 30 raciones de un plato y 5 000
     kcal), el seed los restaura con `PATCH`. La captura
     de solo lectura abre la receta global «Pollo con arroz y brócoli».
   - Panel del entrenador en `/admin` (NUTRI-073): las capturas `entrenador-*`
     entran como Marta Vidal (o Diego Santos, la vista del asistente) por la
     misma página de acceso que el staff. El selector de organización no se
     captura: Marta Vidal solo pertenece a una.
   - Plan del entrenador (NUTRI-054): `manual.plan@nutriforma.dev` (Nuria Gil),
     cliente de **gimnasio** aparte de Javier Torres (cuyo calendario debe quedar
     vacío). El seed le aplica por la API «Semana base» (semana pasada y actual), la
     semana de dieta, «Fuerza A» y «Fuerza B» hoy, fija y anota la sesión y la
     comida de hoy, y valora las tres últimas sesiones anteriores a hoy (dos hechas,
     una omitida). Solo rellena lo que falta. Si su calendario es de la demo de
     trail, las sesiones con deporte distinto de gimnasio se **actualizan en su
     sitio** con `PATCH …/calendar/sessions/:id` (nombre, tipo, notas y ejercicios del
     bloque de gimnasio; «Carrera suave» → «Fuerza B», «Tirada larga» →
     «Acondicionamiento»), porque un `replace` conserva lo que el cliente ya
     completó o valoró y dejaría las dos juntas. Las comidas con más de 10
     raciones (datos erróneos de la demo antigua) se reponen aplicando la semana de
     dieta en `replace`. `{planBreakfastName}` es el desayuno de hoy (la captura
     de la receta lo abre).
   - Si en la BD de desarrollo alguien aceptó a mano la invitación de Laura
     Martín, el seed avisa y no crea otra.
   - Staff: `admin@nutriforma.dev` del seed de desarrollo.
   - Modo soporte del staff (NUTRI-075): las capturas `staff-modo-soporte*`
     abren el panel de «Estudio Vidal» con «Abrir panel» (un `POST`, así
     que se llega con `clicks` desde la ficha de la organización). La de
     actividad pulsa además «Salir» y va la última de las tres para que el
     staff no siga en modo soporte. No envían ningún formulario del panel, pero
     cada ejecución deja eventos «Entra» y «Sale» en `support_events` de esa
     organización (la ficha enseña los 20 últimos). Es el registro de
     auditoría: el seed no los borra.

   - Calendario del cliente (NUTRI-053): las capturas `entrenador-calendario-*`
     aplican la plantilla global «Pretemporada de pádel (4 semanas)» (`{padelProgramBlockId}`,
     `GET …/blocks?origin=global&sport=padel`) a Javier Torres, que juega al pádel,
     desde la web (clicks «Ver vista
     previa» y «Confirmar»), así que crean planes suyos. Para que **Hoy** siga
     mostrando «Tu entrenador prepara tu plan», cada ejecución del seed
     deshace por la API todas las operaciones del calendario de Javier (borra
     los planes que quedan vacíos). `{thisMonday}` es el lunes de la semana
     actual. Las que escriben van después de «vacío» y antes de «sesión» y «mes»,
     que necesitan esos datos: no se puede capturar «sesión» con `--only` sola.

   - Revisión de check-ins (NUTRI-061): Javier Torres tiene siempre un check-in
     pendiente de revisión (se envía uno nuevo si el último ya está decidido) y
     Nuria Gil uno que la entrenadora modificó con un comentario. No hay API
     para decidir: el seed entra en `/admin` con una sesión web (cookie y
     CSRF) y envía el formulario de la revisión, una sola vez. Los ids de las
     revisiones (`{pendingReviewId}`, `{decidedReviewId}`) salen de la bandeja.

   - Generaciones con IA (NUTRI-055): `entrenador-ia` y `staff-revision-ia` solo
     enseñan tarjetas y borradores si hay generaciones terminadas, y el seed no
     las crea (no hay API `/v1`). Antes de capturarlas, créalas con
     `Ai::StartGeneration` y `AiGenerationJob.perform_now(id)` desde
     `bin/dev exec -T web bin/rails runner` (sin `ANTHROPIC_API_KEY` responde el
     `Ai::FakeClient`) y, al terminar, bórralas junto con sus `ai_usages` y los
     borradores. Esas dos capturas se hacen aparte, con `--only`, y sus
     borradores no deben estar al capturar las demás (la biblioteca los listaría).

   - Bloques con IA (NUTRI-056): `entrenador-ia`, `entrenador-ia-bloques`,
     `entrenador-ia-dieta`, `entrenador-ia-bloque-resultado`, `entrenador-bloques-ia`
     y `entrenador-bloque-ia` necesitan generaciones terminadas de «Estudio Vidal»: una de recetas, un `training_program` de gimnasio (con Laura Martín como
     cliente) y un `nutrition_day`, creadas igual que las de NUTRI-055 (con
     `ActiveJob::Base.queue_adapter = :inline` en el `runner` basta). Sus rutas no
     llevan ids: `entrenador-bloque-ia` entra pulsando el nombre del programa
     generado. Al terminar, borra las generaciones, sus `ai_usages`, los bloques
     con `source: "ai"` y los borradores; si no, el resto de capturas de bloques y
     biblioteca los enseñarían. Sin esas generaciones, esas seis capturas fallan.

   - Estilos de imagen (NUTRI-057): `entrenador-estilos-imagen`, `entrenador-estilos-imagen-editar`,
     `staff-estilos-imagen` y `staff-estilos-imagen-editar` necesitan estilos y vistas previas
     terminadas, y el seed no los crea (no hay API `/v1`). Créalos con `Images::SaveStyle` y
     `Images::StartPreview` desde `bin/dev exec -T web bin/rails runner`, y termina las vistas
     previas con `ImagePreviewJob.perform_now(id)` (o déjalas al servicio `worker`, si está levantado; sin
     `FAL_KEY` responde el proveedor de prueba). Las capturas de edición entran pulsando el
     nombre de un estilo que **no** sea el activo (el activo también sale en «Se usa ahora»).
     Al terminar, borra las vistas previas, los estilos y los blobs de Active Storage.

   - Imágenes de elementos (NUTRI-058): `entrenador-imagenes-ficha`, `entrenador-imagenes-lote`,
     `entrenador-imagenes-borradores` y `staff-imagenes-borradores` necesitan estilos y borradores
     de demo, y el seed no los crea (no hay API `/v1`). Con `bin/dev up -d worker` levantado (o
     `ActiveJob::Base.queue_adapter = :inline` en el `runner`): estilos con proveedor `fake` para
     recetas y ejercicios de «Estudio Vidal» (`Gimnasio en luz natural` para ejercicios) y
     globales, tres recetas propias sin foto, un borrador (`Images::StartItem`) del ejercicio
     «Bajada excéntrica a cajón», un lote (`Images::StartBatch` con `ids:`) de dos de esas recetas y
     un borrador de «Bowl de garbanzos y kale» como staff; la tercera receta y «Avena nocturna…»
     quedan para el resumen del lote. Si el CSS de `/admin` sale sin estilos en el panel, ejecuta
     `bin/dev exec web bin/rails tailwindcss:build`. Al terminar, borra las generaciones, sus
     `ai_usages`, los estilos, las recetas extra y los blobs de Active Storage.

   - PDF del plan (NUTRI-039): `entrenador-exportar-pdf*` y `entrenador-pdf-plan` entran como
     `demoCoach` (`coach@demo.nutriforma.dev`, Pablo Ibáñez, de la organización de `demo:seed`),
     abren la ficha de Carla Núñez (padel) desde la lista de clientes y pulsan «Exportar PDF»
     (y «Crear PDF»). **Las dos últimas crean una exportación real** (`plan_exports`, más su
     aviso si fuera larga) en la BD de desarrollo: bórralas al terminar, solo las de la
     ejecución (`PlanExport.destroy_all` en `bin/dev exec -T web bin/rails runner`, que también
     purga el fichero; `demo:clear` las borra con el vínculo). `cliente-hoy-pdf` captura el
     final de Hoy de Nuria Gil con el botón «Abrir PDF de la semana».

   Guarda en `.state.json` los ids que usan las rutas dinámicas.
6. `capture.mjs` entra con cada cuenta (por la pantalla de login real) y
   captura cada pantalla en escritorio (1440×900) y móvil (390×844, DPR 2), con
   `reducedMotion`, locale `es-ES` y zona `Europe/Madrid`. Tapa con un recuadro
   gris cualquier email que no sea de `@nutriforma.dev` (`lib/privacy.mjs`): la
   BD de desarrollo puede tener cuentas reales y las imágenes se commitean. Una
   mayúscula pegada al dominio de demo (el texto de una tarjeta entera, como
   `…@nutriforma.devGratis`) no lo convierte en privado.
7. `check-manual.mjs` falla en dos casos: si un capítulo enseña una imagen que
   no está en `screens.json` o no se ha capturado, y si queda alguna imagen que
   ya no está en la lista. Si una captura no la enseña ningún capítulo, solo
   avisa.

Las cuentas de demo son provisionales. Cuando existan los datos de demo
oficiales (NUTRI-030 y NUTRI-065), se usarán esos.

## Añadir una pantalla

Añade una entrada a `screens.json`:

```json
{ "name": "cliente-hoy", "app": "client", "path": "/plan", "waitFor": "Desayuno · 8:00", "description": "Pestaña Hoy" }
```

| Campo | Valores |
|---|---|
| `name` | kebab-case, único. La imagen se llama `<name>-<viewport>.png` |
| `app` | `client` (web de Expo) o `staff` (web `/admin`: panel del staff y panel del entrenador, NUTRI-073) |
| `path` | ruta. Admite `{trainingPlanId}`, `{sessionId}`, `{runTrainingPlanId}` y `{runSessionId}` (carrera del motor con guía, NUTRI-107; de la cuenta `runner`), `{nutritionPlanId}`, `{athleteUserId}`, `{coachUserId}`, `{organizationId}`, `{clientInvitationCode}`, `{coachedClientLinkId}` (vínculo de Javier Torres), `{coachedClientUserId}` (su usuario), `{planLinkId}`, `{planTrainingPlanId}`, `{planSessionId}` (sesión de hoy del entrenador), `{planDoneSessionId}`, `{planDoneTrainingPlanId}`, `{planSkippedSessionId}`, `{planSkippedTrainingPlanId}`, `{planNutritionPlanId}`, `{thisMonday}` (lunes de esta semana, `YYYY-MM-DD`), `{invitedClientLinkId}` (invitación a Laura Martín), `{memberInvitationToken}` (invitación de miembro sin cuenta), `{accountInvitationToken}` (invitación de miembro con cuenta), `{sessionBlockId}` («Fuerza A»), `{weekBlockId}` («Semana base»), `{programBlockId}` («Bloque 4 semanas»), `{padelProgramBlockId}` (plantilla global de pádel), `{planBreakfastName}` (texto: también vale dentro de `clicks`), `{ownRecipeId}` (receta propia), `{globalRecipeId}` (receta de Nutriforma), `{mealBlockId}` («Desayuno pre-entreno»), `{dayBlockId}` («Día de entreno») y `{nutritionWeekBlockId}` («Semana de dieta base»), `{pendingReviewId}` y `{decidedReviewId}` (revisiones de check-in), `{gymTrainingPlanId}`/`{gymSessionId}`, `{padelTrainingPlanId}`/`{padelSessionId}` y `{trailTrainingPlanId}`/`{trailSessionId}` (la sesión más propia de su deporte de cada clienta de la demo: fuerza; partido o técnica; tirada larga, cuestas o rodaje; NUTRI-110) de `.state.json` |
| `account` | `client`: `athlete` (por defecto), `newcomer`, `coached` (cliente con entrenador), `planned` (cliente con plan y valoraciones), `runner` (la deportista de `demo:seed`, running, para la guía de carrera y para «Tu entrenador» sin entrenador), `coachNotice` (Marta Vidal en la app: solo ve el aviso de que su panel está en la web, `/coach-web`), `demoGym`, `demoPadel` y `demoTrail` (clientas de la organización de `demo:seed`, una por deporte, para la revisión multideporte de NUTRI-110) o `anonymous`. `staff`: `admin` (por defecto), `demoOwner` (Elena Marín, propietaria de la organización de `demo:seed`), `demoCoach` (Pablo Ibáñez, su entrenador), `coach` (Marta Vidal, propietaria: entra al panel del entrenador `/admin/panel`), `assistant` (Diego Santos, asistente de la misma organización) o `anonymous`. Todas entran por el formulario real de `/admin/sign_in` |
| `viewports` | `["desktop", "mobile"]` por defecto |
| `clicks` | textos que se pulsan en orden antes de capturar, con coincidencia exacta, para llegar a un paso interior (opcional). Solo cuenta el primero **visible** (en `/admin` el menú sale dos veces: la barra lateral y el menú del móvil, oculto). Ej.: `["Siguiente", "Alta", "Siguiente"]`. Para un botón solo con icono, `{ "label": "Abrir menú" }` lo busca por su nombre accesible (`aria-label`) |
| `waitFor` | texto que tiene que verse antes de capturar, después de los `clicks` (opcional) |
| `scrollTo` | texto que se lleva a la vista antes de capturar, para pantallas largas que hacen scroll dentro de su propio contenedor, como Hoy en la app (opcional) |
| `pdf` | `{ "link": "<selector CSS>", "page": 1 }` (opcional). En vez de la pantalla, captura la página `page` del PDF al que apunta ese enlace, con la sesión de la cuenta. Chromium headless no tiene visor de PDF: se descarga con la sesión y se dibuja con `pdfjs-dist` (devDependency, JavaScript puro: no necesita nada del sistema, también en Linux) en un canvas (`lib/pdf-page.mjs`) |
| `fullPage` | `true` para capturar toda la página (opcional). No sirve en las pantallas de la app que hacen scroll dentro de su propio contenedor: la captura se queda en el alto de la ventana. En `/admin` sí sirve (la barra lateral se queda en el alto de la ventana) |
| `api` | solo en `client`: `loading` (la API no contesta; se captura a los 1,5 s), `error` (responde 500) u `offline` (la petición falla como sin red). Simula el estado de la pantalla en todas las llamadas a `/v1` salvo la **primera** a cada ruta de la puerta de sesión (`/v1/users/me`, `/v1/profiles/me`, `/v1/auth/*`), para que la app deje entrar; las siguientes a esas rutas (Editar perfil vuelve a pedir el perfil) también fallan. Las capturas `cliente-estado-*` (NUTRI-110) lo usan (opcional) |
| `height` | alto de la ventana en px, entre 200 y 4000, en vez del de serie (opcional). Para las páginas con una barra fija abajo (los editores de bloques, con **Guardar**): con `fullPage` la barra sale a media imagen; con una ventana alta sale al final |

Después ejecuta `run.sh --only <name>` y enseña la imagen en su capítulo con
una ruta relativa (`../img/<name>-mobile.png`).

## Tests

```
cd tools/screenshots && npm test     # node --test: lista de pantallas, rutas estáticas, comprobación del manual, emails privados, dibujo de la página de un PDF (necesita Chromium; se salta sin él)
```
