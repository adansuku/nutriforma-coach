# Plataforma del entrenador — visión y decisiones

> Estado: **aprobada por el propietario el 2026-12-16** como objetivo final del
> producto. Las decisiones marcadas como *(default)* las tomó la factoría sin
> consultar, siguiendo la regla «decide con el default y lo anota»; se pueden
> revisar sin romper nada porque todo el modelo es aditivo.

## Objetivo

Nutriforma pasa a ser una **herramienta premium para entrenadores personales de
cualquier deporte** (trail, running, fuerza, boxeo, pádel, Hyrox, CrossFit,
ciclismo…). El atleta en solitario sigue existiendo (motor de reglas del MVP 1),
pero el producto principal es:

1. **Planificador de entrenamiento** y **planificador de dieta** de alta calidad.
2. **Bloques reutilizables**: el entrenador guarda una sesión, un día de comidas,
   una semana o un programa entero y lo vuelve a aplicar a cualquier cliente o
   fecha en un gesto, **sin arrastrar ejercicio por ejercicio ni comida por comida**.
3. **IA** que genera ejercicios, recetas, sesiones, días de dieta y programas
   completos a partir de un brief, siempre como **borrador** que el entrenador revisa.
4. **Imágenes de calidad** para recetas y ejercicios, generadas con una **API de pago**
   según un **estilo y modelo** configurados en un panel de la aplicación.

## Actores y permisos

| Actor | Qué es |
|---|---|
| **Staff** (`Admin`, backoffice ERB) | Equipo interno de Nutriforma: catálogo global, estilos globales, soporte, todas las organizaciones. Puede entrar al panel de cualquier organización en **modo soporte**, con los permisos de su `owner` y auditado (NUTRI-075). |
| **Organización** | El negocio del entrenador: un entrenador autónomo es una organización de una persona; un club o un estudio tiene varios. |
| **Propietario** (`owner`) | Gestiona la organización: miembros, permisos, estilos de imagen, ajustes de IA, cuotas. |
| **Entrenador** (`coach`) | Trabaja con sus clientes: biblioteca, bloques, planificación, check-ins, mensajes. |
| **Asistente** (`assistant`) | Apoyo: ve los clientes que le asignan y prepara borradores; no asigna ni publica. |
| **Cliente / atleta** (`athlete`) | Usa la app móvil: ve su plan, marca lo hecho, envía check-ins y escribe a su entrenador. |

Matriz de permisos *(default)*:

| Acción | owner | coach | assistant | athlete |
|---|:-:|:-:|:-:|:-:|
| Invitar / quitar miembros, cambiar roles | ✅ | — | — | — |
| Configurar estilos de imagen y la IA de la organización | ✅ | — | — | — |
| Ver todos los clientes de la organización | ✅ | solo los suyos | solo los asignados | — |
| Invitar clientes | ✅ | ✅ | — | — |
| Pasar un cliente a otro entrenador (`reassign_clients`) | ✅ | — | — | — |
| Crear o editar la biblioteca (ejercicios, recetas, bloques) | ✅ | ✅ | solo borradores | — |
| Publicar en la biblioteca y borrar | ✅ | ✅ (lo suyo) | — | — |
| Asignar o editar el plan de un cliente | ✅ | ✅ (sus clientes) | — | — |
| Generar con IA (texto e imagen) | ✅ | ✅ | ✅ (borrador) | — |
| Ver check-ins, progreso y mensajes del cliente | ✅ | ✅ (sus clientes) | ✅ (asignados, solo lectura) | lo suyo |

Implementación: Pundit con scopes por organización y por relación entrenador↔cliente.
Un acceso a datos de otra organización devuelve **404**, igual que hoy entre
usuarios (`context/decisions/pundit-scope-first-then-authorize.md`).
Hecho en NUTRI-043: la matriz vive en un único PORO,
`Organizations::PermissionMatrix` (`context/decisions/permission-matrix-single-poro.md`),
que leen las policies; ya se aplican las celdas de gestión de miembros y de la
organización. Un miembro sin permiso recibe **403**. Las demás celdas se
aplicarán cuando existan sus endpoints.
Hecho en NUTRI-044: nueva fila `reassign_clients` (solo `owner`: cambiar el
entrenador de un cliente o invitar en nombre de otro entrenador). Ya se aplican
`view_clients` (owner todos, coach los suyos, assistant los asignados),
`invite_clients` y `assign_plans` (planes automáticos, archivar y asistentes de
un cliente).
Hecho en NUTRI-045: ya se aplican `edit_library` (owner y coach crean y editan;
assistant solo crea y edita borradores, que siguen siendo borradores) y
`publish_library` (cambiar el estado y borrar: owner todo, coach lo que creó;
un elemento sin creador, solo el owner). Por ahora sobre ejercicios, recetas y
alimentos; los bloques las usarán cuando existan.
Hecho en NUTRI-046: los bloques de entrenamiento ya aplican `edit_library` y
`publish_library` con las mismas reglas que la biblioteca (misma policy). Guardar
como bloque una sesión del plan de un cliente exige además que ese cliente esté
al alcance del usuario en `view_clients`.
Hecho en NUTRI-047: los bloques de dieta usan las mismas celdas; guardar un día
de dieta de un cliente exige `view_clients` como una sesión, escalar a una copia
es crear un borrador (`edit_library`) y escalar el propio bloque es editarlo.
Hecho en NUTRI-048: el calendario del cliente aplica `view_clients` para leer
(su calendario y su historial de operaciones: owner todos, coach los suyos,
assistant los asignados) y `assign_plans` para escribir (aplicar, copiar,
mover, deshacer, reaplicar, borrador del motor y ediciones puntuales: owner
todos, coach los suyos; el assistant recibe 403). Policy `ClientCalendarPolicy`
sobre el vínculo, que comparte con `CoachClientPolicy` el cálculo de alcance
(`ClientReach`). Un cliente fuera de alcance es 404 y un vínculo no activo, 422.
Hecho en NUTRI-050: ya se aplica `view_client_data` a la ficha del cliente
(perfil, objetivos, lesiones, check-ins, progreso y planes): owner todos, coach
los suyos y assistant los asignados en solo lectura (`ClientReach` trata su
`:read_only` como `:assigned`). Antes se acota con `view_clients`, así que un
cliente fuera de alcance sigue siendo 404. El inicio del panel usa
`view_clients`. Un cliente archivado no enseña sus datos al entrenador:
desvinculado, sus datos vuelven a ser solo suyos. Desde NUTRI-074 no hay API
para esto: la web `/admin/panel` usa los query objects directamente (reglas en
`03-api/contrato-api.md` §14).

## Modelo de datos (todo aditivo)

- `users.role` (`athlete` | `coach`, default `athlete`): un entrenador es un usuario
  con la misma autenticación JWT.
- `organizations`, `memberships(user, organization, role)` y
  `coach_clients(organization, coach, client, status)`, más `invitations`
  (token, email, rol, caducidad) para miembros. Las invitaciones de clientes
  viven en la propia fila de `coach_clients` (ver NUTRI-044 abajo).
  Hecho en NUTRI-043: `users.role`, `organizations`, `memberships` e
  `invitations` de **miembros** (`coach` y `assistant`, caducan a los 7 días). El
  registro con `role: coach` crea la organización de una persona. Siguen
  pendientes `coach_clients` (relación entrenador↔cliente), las invitaciones de
  **clientes** y el envío de la invitación por email.
  Hecho en NUTRI-044: `coach_clients` (`invited` → `active` → `archived`, con
  `engine_plans`) y `coach_client_assistants` (asistentes asignados a un
  cliente). Un cliente tiene como mucho un entrenador activo (índice único
  parcial). Diseño de la invitación de clientes *(default)*:
  - **La fila de `coach_clients` es la invitación**; no se usa la tabla
    `invitations`, para que las invitaciones de clientes no se mezclen con los
    flujos de miembros.
  - Código de 8 caracteres de `ABCDEFGHJKLMNPQRSTUVWXYZ23456789` (sin 0/O ni
    1/I), enlace `nutriforma://join/<code>` (web `/join/<code>`), caduca a los
    7 días como las de miembros. Con email, solo esa cuenta puede aceptarla;
    sin email, cualquiera con el código. Aún no se envía email (NUTRI-059).
  - Aceptar falla si la invitación no está abierta o ha caducado, es para otro
    email, el usuario es miembro de esa organización o ya tiene entrenador.
    Archivar una invitación la revoca; el cliente se desvincula archivando.
  - Un entrenador que sale de la organización conserva sus clientes (el owner
    puede reasignarlos); si se borra la cuenta de quien invitó, `invited_by_id`
    queda a nulo.
  - Con entrenador activo y `engine_plans = false` (por defecto), el motor no
    genera planes para el cliente (409 en `/generate`, el job semanal lo
    salta). Check-in y medidas siguen igual. El entrenador escribe sus planes
    desde el calendario del cliente (NUTRI-048).
  Pendiente: el envío de la invitación por email (NUTRI-059). La pantalla de
  clientes del panel (lista, invitar y ficha) está en la web `/admin/panel`
  (NUTRI-073, ver «Dónde vive cada interfaz»).
- **Biblioteca**: `exercises`, `recipes` y `foods` ganan `organization_id` nullable.
  `NULL` es el catálogo global del staff; con valor, es contenido privado de esa
  organización. El generador del atleta en solitario solo usa el global publicado.
  Hecho en NUTRI-045: `organization_id`, `created_by_id` y `copied_from_id` en
  las tres tablas, y `library_favorites` (favoritos por usuario). La biblioteca
  de una organización muestra el global publicado más todo lo suyo; lo global
  es de solo lectura y se **duplica** para editarlo (la copia nace en borrador).
  Los macros de las recetas privadas se calculan desde sus alimentos. Todo lo
  que ve el deportista (generadores, catálogo de la app, sustituciones) y el
  backoffice leen solo el global (`context/decisions/library-on-catalog-tables.md`).
  API en `03-api/contrato-api.md` §11. Hecho en NUTRI-048: el deportista puede
  abrir un ejercicio o una receta privados que estén en su propio plan
  (`GET /exercises/{id}`, `GET /recipes/{id}`); los listados siguen siendo
  solo del global. Hecho en NUTRI-051: la biblioteca de **ejercicios** en el
  panel web (`/admin/panel/library/exercises`), sobre los mismos servicios que
  la API: buscador (`/` lo enfoca) y filtros por deporte, tipo, grupo muscular,
  nivel, origen, estado y favoritos; foto o iniciales; crear y editar
  ejercicios propios (métricas según el deporte, imagen por URL); lo global se
  abre en solo lectura con «Duplicar para editar»; borrar lo propio (si está en
  uso, aviso). Hecho en NUTRI-052: la biblioteca de **recetas** en el panel
  (`/admin/panel/library/recipes`, pestaña junto a Ejercicios): buscador y
  filtros por dieta, sin alérgenos, kcal mínimas y máximas, proteína mínima por
  ración, franja, origen, estado y favoritos; foto o iniciales; recetas propias
  hechas con alimentos (buscador de alimentos: `/` lo abre, Intro añade el
  primero) con los macros por ración calculados al guardar; lo global en solo
  lectura con «Duplicar para editar»; borrar lo propio (si está en uso, aviso);
  el asistente solo en borrador. Default elegido: la **franja** de una receta
  son las etiquetas `breakfast`/`lunch`/`dinner`/`snack` (`Recipe::MEAL_TAGS`,
  sin migración) y una receta sin ninguna encaja en todas las franjas (filtro
  `meal_type` también en la API §11). Pendiente: crear alimentos propios desde
  el panel (la API ya lo permite) y la subida de imágenes (NUTRI-058).
- **Deportes**: tabla `sports` (clave, nombre i18n, tipos de sesión, métricas). Las
  columnas `sport` actuales siguen siendo strings y se validan contra esa tabla.
  Hecho en NUTRI-049: el motor solo genera entreno para los deportes
  `engine_supported` (gimnasio, trail, running, fuerza); el resto los planifica el entrenador.
  Desde NUTRI-108 la app deja elegir cualquier deporte activo y, sin entrenador, los
  demás reciben un plan general de fuerza (PROVISIONAL, `05-reglas/motor-reglas.md` §4.4).
  **Foco (propietario, 2026-12-18):** es una herramienta para entrenadores de
  gimnasio, pádel, boxeo, trail… por igual, no una app de corredores. Prioridad:
  catálogo y plantillas de cada deporte, el deporte «Gimnasio» y una demo
  variada (NUTRI-114, NUTRI-115). Afinar el motor automático de carrera
  (NUTRI-109) queda aparcado.
  Hecho en NUTRI-114 (catálogo y plantillas para cada deporte; **contenido
  PROVISIONAL, pendiente de validar por el socio experto**, checklist en
  `05-reglas/motor-reglas.md` §5, punto 13: ejercicios, plantillas, pesos
  oficiales de Hyrox escritos de memoria y activación de `engine_candidate`
  ejercicio a ejercicio tras revisarlo):
  - **Contenido.** Ejercicios por deporte en `backend/db/catalog/exercises/*.yml` y
    plantillas en `backend/db/catalog/templates/*.yml` (+ `nutrition.yml`), cargados
    por `catalog:exercises` y `catalog:templates` (parte de `catalog:seed`),
    idempotentes y sin borrar nada. Cada deporte activo tiene al menos 10
    ejercicios globales y 2 plantillas.
  - **Bloques globales.** `blocks.organization_id` admite nulo (migración aditiva) y
    `blocks.catalog_key` identifica cada plantilla. Las organizaciones ven las
    publicadas, las **duplican** (copia profunda: todos los hijos, en borrador) y
    las **aplican**, pero no las editan. Un bloque global solo contiene bloques
    globales. Decisión en `context/decisions/global-block-templates.md`.
  - **Motor intacto.** `exercises.engine_candidate` (por defecto `true`): los
    ejercicios de los ficheros nacen en `false` y `GenerateTrainingPlan` solo
    prescribe los `true`, para que contenido sin revisar no llegue a un deportista.
  - **API.** `GET /blocks` admite `origin` = `organization` | `global` | `all`
    (`03-api/contrato-api.md` §12).
  - **Panel.** Pestaña «Plantillas de Nutriforma» en la biblioteca
    (`/admin/panel/library/templates`: filtros de deporte y tipo, vista previa de
    solo lectura y «Duplicar en mis bloques»), filtro de deporte y enlace a las
    plantillas en Bloques, y las plantillas en el diálogo de aplicar del
    calendario. Manual: `docs/manual/entrenador/plantillas.md`.
- **Bloques** (`blocks`): una sola tabla con `kind`
  (`training_session`, `training_week`, `training_program`, `meal`,
  `nutrition_day`, `nutrition_week`), organización, deporte, etiquetas y estado.
  - Los bloques hoja tienen ítems normalizados: `block_exercises` (ejercicio, series,
    repeticiones/tiempo/distancia, intensidad, descanso, rondas, notas, orden) y
    `block_recipes` (receta, ración, franja horaria).
  - Los bloques compuestos referencian otros bloques mediante
    `block_slots(parent, child, day_offset, position)`. Una semana tiene sesiones por
    día y un programa tiene semanas.
  Hecho en NUTRI-046: `blocks`, `block_exercises` y `block_slots` para los tres
  tipos de entrenamiento (sesión, semana y programa), con API en
  `03-api/contrato-api.md` §12 (listado con filtros, CRUD, duplicar, guardar una
  sesión de un cliente y calendario expandido con el PORO `Blocks::Schedule`).
  Un programa de 4 semanas se monta con 3 sesiones guardadas sin repetir ningún
  ejercicio (`context/decisions/blocks-single-table-with-slots.md`). Defaults
  elegidos:
  - `organization_id` NOT NULL (hasta NUTRI-114): no había bloques globales del
    staff. Desde NUTRI-114 admite nulo (ver «Hecho en NUTRI-114» en Deportes).
  - Composición **por referencia**: editar una sesión cambia las semanas y
    programas que la usan, y un bloque en uso no se puede borrar. Duplicar es
    **superficial**: copia los ejercicios, pero los huecos siguen apuntando a los
    mismos hijos. Semana: sesiones en los días 0–6; programa: semanas o
    programas en múltiplos de 7; sin ciclos y como mucho 4 niveles.
  - `source` (`manual` | `plan` | `ai`) indica el origen; `plan` es una sesión
    guardada desde el plan de un cliente, que debe estar al alcance del usuario
    en `view_clients` (cualquier vínculo salvo una invitación pendiente).
  - `version` sube en cada edición y sirve de bloqueo optimista opcional (409
    si se edita una versión vieja).
  - Las métricas propias del deporte van en `block_exercises.metrics` y se
    validan contra la tabla `sports`.
  Hecho en NUTRI-047: los tres tipos de dieta (`meal`, `nutrition_day`,
  `nutrition_week`) con la tabla `block_recipes` (receta, raciones, tipo de
  comida, hora y notas), totales de kcal y macros calculados por el backend
  (por receta, por comida, por día y por semana, con la media diaria de la
  semana), etiquetas de dieta y alérgenos derivados de las recetas, filtro por
  receta, **escalar** una comida o un día a un objetivo de kcal y guardar como
  bloque un día del plan de nutrición de un cliente. Mismos endpoints y
  permisos que los de entrenamiento (`03-api/contrato-api.md` §12; decisión en
  `context/decisions/nutrition-blocks-leaf-days-totals-on-read.md`). Defaults
  elegidos:
  - El **día de nutrición es un bloque hoja** con sus `block_recipes` (cada
    fila con su `meal_type`), no un compuesto de bloques `meal`: guardar el día
    de un cliente no crea un bloque por comida, y las comidas del día salen de
    agrupar las recetas por tipo. Un bloque `meal` es una comida suelta
    reutilizable; meterla en un día copia sus recetas (editor, NUTRI-052).
    La semana de nutrición sí es compuesta: días en los días 0–6, como mucho
    uno por día.
  - Los **totales se calculan al leer y nunca se guardan**: los macros de una
    receta propia pueden cambiar después de guardar el bloque.
  - **Escalar** crea por defecto una **copia en borrador** (no destructivo,
    nombre "<nombre> · 2000 kcal"); cambiar el propio bloque (`in_place`) es
    opcional. Las raciones se redondean a 0,01, así que el total queda dentro
    de ±2 % del objetivo. Las **semanas no se escalan**: sus días se comparten
    con otras semanas.
  - La **media diaria** de una semana divide entre los días que tiene, no
    entre 7.
  - Desde un día del plan de un cliente, la hora de cada comida es la de su
    horario (sus horas de comida o las de por defecto) y una comida sin
    raciones cuenta como 1.
  Aplicar bloques al plan de un cliente, con el aviso de dieta y el bloqueo por
  alergias, quedó hecho en NUTRI-048 (abajo). Hecho en NUTRI-051: los editores
  de bloques de **entrenamiento** en el panel web (`/admin/panel/blocks`, sin
  cambios en la API ni en el esquema): lista por tipo con buscador, duplicar y
  borrar; editor de sesión con la biblioteca al lado (Enter añade el primero),
  campos de la pauta según el deporte, duplicar y mover filas (botones o
  Alt+↑/↓); editor de semana con 7 días en el que se marcan varios días y una
  sesión guardada se coloca en todos de un gesto (una semana de 4 sesiones en
  menos de un minuto); editor de programa con «Repetir ×N» y etiquetas
  «Semana 1…N». Se guarda todo el bloque de una vez (⌘/Ctrl+S) con la
  `version`: si otro lo guardó antes, aviso y «Recargar» sin perder el
  borrador. El asistente solo trabaja en borrador. Defaults elegidos: reordenar
  con botones y teclado, sin arrastrar; la duración se edita en minutos, o en
  segundos en los deportes con `work_seconds`. Hecho en NUTRI-052: los editores
  de bloques de **dieta** en el mismo panel (lista con dos grupos de pestañas,
  Entreno y Dieta, y en los de dieta kcal, macros, etiquetas de dieta y
  alérgenos): comida (con franja opcional para toda la comida), día por las 4
  franjas de `Meal::TYPES` con su hora, raciones de 0,25 en 0,25 y «Añadir
  comida guardada», y semana de 7 días con varios días marcados a la vez.
  Totales en vivo por fila, franja y día, barra de macros, objetivo y
  desviación, y «Escalar a objetivo». Defaults elegidos:
  - El **objetivo** se guarda en el bloque (`blocks.target` jsonb, aditivo:
    `{ kcal, protein, carbs, fat }`, todo opcional; solo tipos de dieta; en una
    semana es por día y se compara con la media diaria). Así un «día tipo de
    2 400 kcal» conserva su objetivo al recargar. Escalar fija `target.kcal` y
    escala los objetivos de macros por el mismo factor. Objetivos por cliente:
    fuera (los bloques no son de un cliente).
  - Los **totales en vivo los calcula el servidor**: el editor envía el
    formulario a un endpoint de vista previa ~300 ms después de cada cambio
    (`Blocks::DraftNutrition`, mismo cálculo que `Blocks::NutritionQuery`), sin
    sumar macros en el navegador. «Incompleto» si una receta no tiene kcal.
  - **Desviación**: «En objetivo» hasta ±5 %, «Cerca» hasta ±10 %, «Lejos» más
    allá. Bandas **provisionales**, pendientes del socio experto.
  - **Escalar** solo un bloque guardado y sin cambios pendientes (el botón se
    desactiva), en copia por defecto o en el propio bloque.
  - «Añadir comida guardada» **copia** las recetas de la comida en la franja
    (no la referencia); en la semana, marcar un día ocupado lo sustituye.
  Pendiente: favoritos sobre bloques.
  Hecho en NUTRI-053: aplicar bloques desde el calendario del panel (ver
  «Dónde vive cada interfaz»).
- **Aplicar un bloque** copia su contenido al plan del cliente en fechas concretas,
  como instantánea con traza (`source_block_id`). Editar el plan del cliente no toca
  la plantilla, y editar la plantilla no cambia los planes ya asignados. Hay una
  acción explícita para «reaplicar».
- Los planes ganan `origin` (`engine` | `coach` | `ai`) y fecha real (NUTRI-023). Si el
  cliente tiene entrenador, el plan es el del entrenador. Si no, el motor sigue
  generando como en el MVP 1. El entrenador puede pedir al motor un borrador y editarlo.
  Hecho en NUTRI-048: `origin` y `source_block_id` en `training_plans`,
  `nutrition_plans`, `sessions` y `meals`; las sesiones ganan nombre, deporte,
  notas y orden en el día (varias por día), los ejercicios toda la pauta de un
  bloque y las comidas hora, notas y orden. Nueva tabla `calendar_operations`
  (registro con instantánea para deshacer; decisión en
  `context/decisions/calendar-operations-log-with-snapshot-undo.md`). API del
  calendario en `03-api/contrato-api.md` §13: leer un rango, aplicar un bloque
  (una vez o repetido hasta una fecha, con días de la semana opcionales),
  copiar un rango a otras fechas, mover, borrador del motor de una semana,
  deshacer, historial, reaplicar y ediciones puntuales. Defaults elegidos:
  - **Motor y calendario no se pisan** (provisional): con `engine_plans: true`
    el calendario es de solo lectura (`422 engine_plans_enabled`), y el motor
    nunca sobrescribe un plan con `origin` distinto de `engine` (lo salta).
  - **Reaplicar** solo el último eslabón: una aplicación ya reaplicada deja de
    ser reaplicable hasta que se deshace su `reapply`.
  - **Rejilla de semanas**: una fecha va al plan del cliente (de ese tipo) que
    la cubre; si no hay, se crea uno en la rejilla de 7 días anclada en su
    último plan de ese tipo (si no, del otro tipo; si no, el lunes ISO). Plan
    nuevo con el `origin` de la operación, `status: active` y `week` = la mayor
    + 1 (ordinal de creación). Objetivos de nutrición: los del último plan de
    nutrición; si no, los del motor para su perfil; si no, nulos.
  - **Reemplazar** solo quita lo de las fechas que reciben algo (entreno: las
    sesiones del día; día o semana de dieta: las comidas del día; bloque
    `meal`: las comidas del mismo tipo). Copiar y el borrador del motor vacían
    todo el rango destino del alcance. **Lo completado nunca se borra** (se
    conserva y se informa). `append` añade detrás.
  - `dry_run` devuelve los conflictos, avisos y bloqueos sin escribir nada.
    Alérgeno del cliente → 422; dieta o deporte que no encajan → aviso, y se
    aplica igual.
  - Se aplican bloques en **borrador o publicados**: el entrenador que aplica
    es la revisión humana. Máximo 364 días por aplicación; copiar, hasta 28 días
    a 1–12 destinos; leer, hasta 92 días.
  - **Deshacer** es una pila: la última operación no deshecha del cliente.
    Restaura las filas quitadas con sus ids originales y borra los planes
    creados que quedan vacíos. Las **ediciones puntuales no son operaciones** y
    no se deshacen; deshacer una aplicación borra sus filas aunque se editaran
    después.
  - **Reaplicar** solo un `apply` no deshecho: cambia sus filas aún vivas y no
    completadas por el contenido actual del bloque, en las mismas fechas, sin
    tocar lo que pusieron otras operaciones. Es otra operación deshacible.
  - **Borrador del motor**: una semana desde una fecha, con los builders del
    motor (respeta lesiones, dieta y alergias) y `origin: engine`. No hay paso
    de publicar: lo que escribe el entrenador lo ve el cliente al momento.
  - **Lado del deportista**: el listado de planes pone primero el actual
    (empezados primero, el más reciente; luego los próximos), porque la app
    abre el primero; los días de entreno traen `session_ids` (todas las
    sesiones del día) además de `session_id`.
  Hecho en NUTRI-053: la pantalla del calendario en el panel `/admin/panel`
  (semana y mes, panel de bloques, aplicar, copiar, borrador del motor, mover,
  deshacer, historial y ediciones puntuales), solo interfaz sobre los mismos
  servicios, sin API ni esquema nuevos.
  Pendiente: avisar al cliente de los cambios (NUTRI-029/059) y `origin: ai`
  (solo reservado).

## Dónde vive cada interfaz *(decisión del propietario, 2026-12-17)*

- **Panel del entrenador: en la web `/admin`**, el backoffice en Rails (ERB, Tailwind,
  Hotwire). El entrenador, el centro y su equipo (owner, coach, assistant) gestionan
  desde ahí a sus clientes: fichas, planes de entreno y dieta, bloques, calendario,
  check-ins, mensajes, IA y estilos de imagen.
  - **Un solo sitio para staff y entrenadores.** La misma página de acceso acepta
    cuentas de staff (`Admin`) y usuarios con membresía en una organización. La sesión
    va por cookie, sin tocar el JWT de la API. El menú depende de quién entra. Las rutas
    del entrenador no chocan con las del staff (por defecto `/admin/panel/…`, provisional).
  - **Escritorio primero, adaptado a móvil.** Planificar, editar bloques, la biblioteca
    y la IA son trabajo de escritorio. En el móvil, la misma web sirve para lo rápido:
    ver cómo van los clientes, revisar check-ins y contestar mensajes.
  - **Hotwire** (Turbo Frames/Streams, Stimulus; arrastrar con SortableJS por importmap,
    siempre con alternativa con botones). Sin un segundo framework de JS. Las pantallas
    usan los service y query objects directamente, no la API por HTTP.
  - **Hecho en NUTRI-053** (calendario del cliente en `/admin/panel/clients/:id/calendar`,
    valores provisionales en `AUTOPILOT.md`):
    - Arrastrar con **HTML5 nativo** (Stimulus), no SortableJS: se suelta sobre
      celdas de día, no en una lista ordenable. Cada arrastre tiene su botón.
    - **Aplicar, copiar y borrador del motor pasan siempre por una vista previa**
      (`dry_run`) y solo escriben al confirmar; los alérgenos bloquean «Confirmar».
    - **`/admin/panel/calendar` es un selector de cliente** (activos a su alcance);
      el calendario es por cliente.
    - **Kcal del día** calculadas en el servidor (kcal de la receta × raciones) y
      comparadas con el `target_kcal` del plan de nutrición que cubre el día, con
      las bandas provisionales de siempre (±5 % / ±10 %).
    - Vínculo **invitado o archivado** → vuelve a la ficha con un aviso (la API
      responde `422 client_not_active`).
    - Lo **completado** se puede editar pero no borrar ni mover.
    - **«Guardar como bloque»** crea siempre un borrador.
    - Con `engine_plans: true` o como asistente, el calendario es de solo lectura.
  - Puntos de corte: desde 1024 px, barra lateral con textos; de 768 a 1023 px, solo
    iconos; por debajo de 768 px, barra superior con menú desplegable.
  - Tickets: NUTRI-073 (acceso, navegación, inicio, clientes y ajustes), 051–053
    (editores y calendario), 055–058 (IA e imágenes), 059–061 (avisos, mensajes y check-ins).
  - **Hecho en NUTRI-073** (valores provisionales en `AUTOPILOT.md`):
    - **Acceso doble.** `/admin/sign_in` prueba primero el `Admin` (Devise) y, si
      falla, un `User` con contraseña válida y alguna membresía. Ese usuario entra en
      el scope de Warden `:coach`: cookie de sesión, sin JWT y sin autenticar `/v1`
      (`context/decisions/coach-web-session-warden-scope.md`). Un deportista sin
      membresía ve «tu sitio es la app». Mismo email en `Admin` y `User`: gana el
      `Admin`. Entrar con un tipo cierra el otro; cerrar sesión limpia los dos.
      «Recordarme» no aplica al entrenador.
    - **Rutas** `/admin/panel/…` (módulo `Backoffice::Panel`, helpers
      `backoffice_panel_*`): inicio, `clients` (lista, `new`, ficha, archivar o
      revocar), `settings` (miembros, roles, invitaciones) y `calendar`, `library`,
      `blocks`, `messages` y `ai` (hoy «Próximamente»; desde NUTRI-055 es «Generar con IA»). Un entrenador que abre una
      ruta del staff vuelve a `/admin/panel`; el staff que abre `/admin/panel`
      vuelve a `/admin`, salvo en modo soporte (abajo).
    - **Alta e invitaciones en la web (NUTRI-100).** Páginas públicas, sin JWT:
      `/admin/sign_up` (nombre, email, contraseña y nombre de la organización;
      enlazada desde `/admin/sign_in`) y `/admin/invitations/:token` (aceptar una
      invitación de miembro, con cuenta nueva o existente). Ambas dejan iniciada
      la sesión `:coach`. En Ajustes, el propietario copia el enlace de cada
      invitación pendiente. El nombre y el de la organización son obligatorios en
      la web *(provisional)*.
    - **Equipo del cliente (NUTRI-101).** En la ficha de un cliente activo, el
      bloque «Equipo» muestra el entrenador responsable y los asistentes. El
      propietario cambia el entrenador (solo con dos o más entrenadores en la
      organización) y puede elegirlo al invitar a un cliente; el propietario y el
      entrenador del cliente asignan y quitan asistentes; el asistente solo lee.
      Mismos endpoints y permisos que la API; sin cambios de contrato ni de
      esquema. El asistente no ve las invitaciones pendientes en Inicio.
    - **Organización activa:** la elegida en la sesión si sigue siendo suya, si no
      la membresía más antigua. Con varias membresías, un selector en el menú
      (`PATCH /admin/panel/organization`).
    - **Permisos:** las mismas políticas de Pundit y la misma matriz que la API.
      Un recurso fuera de tu alcance o de otra organización → 404; algo que tu rol
      no permite en tu organización (el asistente invita, el coach toca miembros)
      → página 403.
    - **Puntos de corte** como arriba (menú desplegable con Stimulus,
      `aria-expanded`, Esc lo cierra). Se aplican también al staff, sin cambiar el
      escritorio.
  - **Hecho en NUTRI-054** (el cliente ve y sigue el plan; valores provisionales): el
    deportista ve las notas del entrenador, la pauta completa y todas las sesiones del
    día; marca una sesión como hecha (con RPE y comentario) o no hecha, y el
    entrenador lo lee en la ficha («Sesiones recientes», 14 días) y en el calendario.
    El entrenador puede impedir los cambios de ejercicios o recetas en un bloque, una
    sesión o una comida (por defecto se permiten). Fuera: avisos y revisión del
    check-in.
  - **Hecho en NUTRI-061** (revisión del check-in por el entrenador; valores
    provisionales): con un vínculo activo, el ajuste semanal del motor no se aplica
    solo, queda como propuesta en la bandeja `/admin/panel/checkins`. El entrenador
    (o el propietario; el asistente solo lee) lo aplica, lo modifica o lo descarta,
    con un comentario opcional. Límites al modificar: calorías ±20 %, volumen entre
    −60 % y +30 %. Con planes propios (`engine_plans` apagado), aplicar o modificar
    ajusta los próximos 7 días del calendario como una operación que se puede
    deshacer; con planes automáticos, el motor genera la semana siguiente con el
    ajuste. Un check-in nuevo sustituye al pendiente anterior y desvincular
    descarta el pendiente. El deportista ve en la app «Tu entrenador lo revisará»
    y luego la decisión y el comentario, nunca la propuesta.
- **Mensajes entrenador ↔ cliente (NUTRI-060).** Una conversación 1:1 por vínculo
  con el cliente, en el panel (**Mensajes**, el botón de la ficha y **Comentar** en el
  calendario) y en la app (burbuja en Hoy con contador). Un mensaje puede enlazar una
  sesión o una comida del cliente. Se actualiza por sondeo cada 15 s (Action Cable
  queda como mejora). La imagen adjunta es un enlace `https` (provisional: aún no hay
  almacenamiento). Escriben el propietario y el entrenador del cliente; el asistente
  solo lee. Al archivar el vínculo, la conversación queda en solo lectura.
- **App (Expo): solo del deportista.** Marca entrenos y comidas, hace el check-in,
  recibe avisos y mensajes, y ve a su entrenador («Tu entrenador»). No tiene pantallas
  del entrenador.
  - **Aviso para entrenadores (NUTRI-074).** Una cuenta de entrenador que entra en la
    app va siempre a `/coach-web`: «Cuenta de entrenador», «Tu panel de entrenador
    está en la web», una frase que explica que la app es la de sus deportistas, la
    dirección del panel (`<servidor>/admin`, se puede seleccionar y copiar), el botón
    **Abrir el panel web** (lo abre en el navegador) y **Cerrar sesión**. Nunca ve el
    formulario de perfil ni el plan del deportista.
- **Historia.** NUTRI-050 construyó un primer panel dentro de la app (grupo de rutas
  `(coach)`, `/panel`), con dos endpoints de lectura para él (inicio y ficha del
  cliente). NUTRI-073 lo sustituyó por el de `/admin` y NUTRI-074 lo borró de la app,
  junto con esos dos endpoints, sin dejar código muerto. Su lógica (ventanas del
  inicio, alertas, reglas de la ficha) sigue viva en los query objects que usa la
  web; ver `03-api/contrato-api.md` §14.
- **Backoffice de staff**: en el mismo `/admin`, con el menú de staff: catálogo global,
  usuarios, organizaciones, estilos globales y la cola de revisión de la IA.
  El staff ve todo: desde Organizaciones abre el panel de cualquier organización en
  **modo soporte**, con los permisos del owner, una barra que lo avisa y cada acción
  registrada (NUTRI-075, pedido por el propietario el 2026-12-17).
  - **Entrar y salir.** «Abrir panel» en el listado y en la ficha de la organización
    (`POST /admin/organizations/:id/support`); «Salir» en la barra de soporte
    (`DELETE /admin/panel/support`) vuelve a la ficha. El modo vive en la sesión del
    `Admin` (`session[:support_organization_id]`): cerrar sesión o entrar como
    entrenador lo termina. Un entrenador no puede activarlo.
  - **Permisos** *(provisional)*: los del `owner` de esa organización y de ninguna
    otra (otra organización → 404). Las políticas reciben un `SupportActor` (PORO)
    en lugar de un `User`, sin membresía ni usuario falso en la BD.
  - **Autoría y auditoría.** Lo que crea el staff queda sin autor
    (`created_by_id`/`invited_by_id` nulos), así que solo un owner lo publica o lo
    borra; quién fue lo guarda `support_events` (entrar, salir, crear, editar,
    borrar). La ficha de la organización enseña los 20 últimos.
  - **Lo personal no aplica:** favoritos y su filtro ocultos, selector de
    organización oculto, y al invitar un cliente el staff elige el entrenador
    (por defecto, el owner más antiguo).
  - Fuera: suplantar a un `User` concreto o al deportista, y niveles de permiso del
    staff (soporte de solo lectura). Decisión en
    `context/decisions/staff-support-mode-actor.md`.

## Planificación sin fricción

- **Biblioteca** con buscador, filtros (deporte, grupo muscular, material, nivel,
  etiquetas, alérgenos, macros) y favoritos.
- **Editor de bloque**: listas ordenables, edición en línea de series y
  repeticiones, duplicar ítem y añadir desde la biblioteca con búsqueda rápida.
- **Calendario del cliente** (semana y mes): aplicar un bloque a un día, una semana o
  un rango, duplicar una semana, mover sesiones entre días, «copiar la semana a…»
  y deshacer. Se aplica un bloque entero en un gesto, no ítem a ítem.
- **Guardar como bloque** cualquier cosa del plan de un cliente.
- **Nutrición**: los totales de macros y kcal del día y de la semana los calcula el
  backend. El editor muestra la desviación respecto al objetivo del cliente y
  respeta dietas y alergias (NUTRI-022).
- **Deportes**: cada deporte define sus tipos de sesión y métricas. Por ejemplo,
  boxeo usa rondas de 3 minutos con descanso, trail usa desnivel y zonas, pádel
  usa ejercicios técnicos y fuerza, y la fuerza usa series, repeticiones y RIR.

## IA *(default)*

- Gema `anthropic`, adaptador `Ai::Client` con `Ai::FakeClient` en test y en
  desarrollo sin clave. Modelo configurable: por defecto `claude-haiku-5-5` para
  generación masiva y `claude-sonnet-5-5` para programas completos.
- Genera **ítems** (ejercicio, receta con alimentos y macros) y **bloques** (sesión,
  día de dieta, semana, programa) a partir de un brief: deporte, objetivo, nivel,
  material, restricciones y cliente concreto si lo hay.
- Todo entra como `draft` con `source: ai`. **El entrenador es la revisión humana**:
  revisa, edita y publica. El contenido global de la IA del staff pasa por la cola
  «Revisar IA» del backoffice.
- Las líneas rojas clínicas de `docs/06-microbiota/` siguen vigentes: no diagnostica,
  no hace low-FODMAP autoadministrado y valida que una dieta no contenga alérgenos
  declarados.
- El uso se registra en `ai_usages` (organización, tokens, coste estimado) y hay una
  cuota por organización.

- **Hecho en NUTRI-055** (generar ejercicios y recetas; valores provisionales en
  `AUTOPILOT.md`, decisión en `context/decisions/ai-generation-adapter-and-validation.md`):
  - **Adaptador.** `Ai::Client` con `Ai::AnthropicClient` (gema `anthropic`, salida
    estructurada con esquema JSON) y `Ai::FakeClient` (test y desarrollo sin
    `ANTHROPIC_API_KEY`). Modelo en `AI_MODEL`, por defecto `claude-haiku-5-5`.
    Tabla de precios en `backend/config/ai.yml` *(provisional)*: modelo sin precio →
    coste 0 y aviso en el log.
  - **Validación.** Nada se guarda sin validar la salida (tipos, niveles, métricas del
    deporte, longitudes). Las recetas se montan **solo con alimentos candidatos de la
    biblioteca**, ya filtrados por los alérgenos excluidos y por sin gluten / sin
    lactosa; la IA devuelve `food_id` y gramos, y los macros los calcula el backend.
    La etiqueta vegetariana/vegana se toma del encargo *(provisional: los alimentos
    no tienen etiqueta de dieta)*. Líneas rojas clínicas en el prompt y con
    `Ai::RedLines`, que rechaza el texto con diagnósticos, low-FODMAP, curar, etc.
  - **Estados** de la generación: `queued`, `running`, `succeeded`, `partial` (algún
    ítem rechazado), `failed` (`quota_exceeded`, `refused`, `invalid_output`,
    `client_error`, `timed_out` si a los 30 min sigue sin terminar). Los ítems
    rechazados se guardan con su motivo.
  - **Cuota** mensual de tokens por organización: 2 000 000 por defecto
    (`AI_MONTHLY_TOKEN_LIMIT`, *provisional*) y `organizations.ai_monthly_token_limit`
    para cambiarla; sin interfaz para editarla todavía. El staff no tiene límite,
    pero se registra su uso. Se comprueba al pedir y otra vez en el job.
  - **Aviso** `generation_done` al entrenador que lo pidió cuando termina.
  - **Pantallas.** Panel `/admin/panel/ai` (formulario, medidor de uso, últimas 20
    generaciones, refresco cada 3 s mientras corre) y botón «Generar con IA» en las
    dos pestañas de la biblioteca; los borradores llevan la etiqueta «IA».
    Permiso `generate_ai`: propietario y entrenador, y el asistente solo borradores.
    Staff: `/admin/ai_review` genera contenido **global** y permite «Publicar» y
    «Descartar» cada borrador. Sin API `/v1` (contrato §11).
  - Los estilos de imagen están hechos en NUTRI-057 (abajo); las imágenes de cada ítem están hechas en NUTRI-058 (abajo). Los bloques con IA están en NUTRI-056 (abajo).

- **Hecho en NUTRI-056** (generar bloques completos; valores provisionales en
  `AUTOPILOT.md`, decisión en `context/decisions/ai-block-generation-plan.md`):
  - **Tipos.** Entreno: sesión, semana y programa (`training_session`,
    `training_week`, `training_program`). Dieta: día y semana (`nutrition_day`,
    `nutrition_week`). Solo para organizaciones (la IA no genera bloques globales,
    aunque desde NUTRI-114 existan): el staff sigue generando ejercicios y recetas.
  - **Encargo.** Deporte (obligatorio en entreno), objetivo, nivel, material, semanas
    (programa, 2–16, por defecto 4), días por semana (1–7, por defecto 3), minutos por
    sesión, zonas lesionadas, dieta y alérgenos excluidos, kcal diarias y comidas al
    día (dieta), y notas.
  - **Cliente opcional.** Con un cliente (vínculo activo dentro del alcance de quien
    pide) se mezclan en el encargo sus lesiones, alergias, dieta, kcal del último plan
    y, si faltan, deporte, nivel, material y días del perfil. **Su nombre y su email
    nunca se envían al modelo.**
  - **Candidatos de la biblioteca publicada.** La IA elige por id ejercicios
    (deporte del encargo, sin los grupos musculares de las zonas lesionadas, regla
    R11; en casa sin los de gimnasio) o recetas (sin alérgenos prohibidos y acordes a la
    dieta) de la biblioteca **publicada**. Solo crea elementos nuevos si faltan (como
    mucho 5), como borradores con las validaciones de NUTRI-055.
  - **Reglas duras y blandas.** Duras: una fila se **descarta** si el elemento no existe,
    carga una zona lesionada, lleva un alérgeno o no es de la dieta, tiene una pauta fuera
    de rango o texto de línea roja (la generación queda «terminada en parte»); y la
    generación **falla** (`invalid_output`) si queda vacía la raíz, una sesión o un día sin
    filas, una semana sin huecos, o el programa no suma las semanas pedidas. Blandas
    (**avisos**, se guarda igualmente y salen en «Revisar»): salto de volumen entre
    semanas, series por encima del nivel, días por semana distintos del pedido y kcal a
    más de un 5 % del objetivo.
  - **Kcal.** Las raciones de cada día las **escala el backend** al objetivo; el modelo
    no calcula calorías.
  - **Resultado.** El árbol entero (sesiones o días, semanas y raíz) se guarda en una
    transacción como **borrador** con `source: "ai"`. Las semanas y programas apuntan a
    las sesiones, igual que los bloques manuales (una sesión se comparte entre semanas).
  - **Modelo.** `AI_BLOCK_MODEL`, por defecto `claude-sonnet-5-5` *(provisional)*; los
    ítems siguen con `AI_MODEL`. Sin API `/v1` (contrato §11).
  - **Pantallas.** `/admin/panel/ai` con los tipos de bloque y el selector de cliente;
    tarjeta del resultado con «Abrir en el editor», resumen y «Revisar: N diferencias con
    el encargo»; botón «Generar con IA» en `/admin/panel/blocks`; etiqueta «IA» y aviso
    «Generado con IA: revísalo antes de publicarlo» en la lista y el editor mientras es
    borrador.
  - Fuera de alcance: aplicarlo al calendario (se hace desde el calendario), métricas
    por deporte en cada fila, regenerar o comparar versiones.

- **Hecho en NUTRI-057** (panel de estilos de imagen y vista previa; valores provisionales en
  `AUTOPILOT.md`, decisión en `context/decisions/image-provider-adapter-and-styles.md`):
  - **Tablas.** `image_styles` (global si `organization_id` es nulo) e `image_generations`
    (hoy solo vistas previas; NUTRI-058 las reutiliza), más las tres de Active Storage con
    ids uuid. Detalle en `docs/02-datos/esquema-bd.md`.
  - **Proveedores.** `Images::Provider` con **fal.ai** (por defecto, `FAL_KEY`), **OpenAI
    Images** (`OPENAI_API_KEY`) y `Images::FakeProvider` (PNG determinista, sin red). El real
    solo se usa si su clave está puesta y no es test; si no, se usa el falso y la
    generación guarda el proveedor realmente usado («Proveedor de prueba: falta FAL_KEY»),
    igual que `Ai::Client`.
  - **Modelos y precios** *(provisionales, USD por imagen, `backend/config/images.yml`)*:
    fal `fal-ai/flux-lora` 0,035 (por defecto), `fal-ai/flux/dev` 0,025 y
    `fal-ai/flux-pro/v1.1` 0,04; OpenAI `gpt-image-1` 0,063 (calidad media, horizontal);
    falso `fake-v1` 0. OpenAI ignora la semilla y la URL de estilo; la URL (LoRA) solo
    la usa `fal-ai/flux-lora`.
  - **Un estilo activo por ámbito y tipo** *(provisional)*: índices únicos parciales
    (organización + tipo, y global + tipo). Guardar uno como activo desactiva el anterior en
    la misma transacción (`Images::SaveStyle`). `ImageStyle.effective_for(organización,
    tipo)`: el activo de la organización, si no el global activo, si no nada (lo usará
    NUTRI-058).
  - **Vista previa.** `Images::StartPreview` (el elemento de muestra debe ser de la
    biblioteca del actor; una sola en marcha por estilo) → `ImagePreviewJob` →
    `Images::RunPreview`. Estados `queued`, `running`, `succeeded`, `failed` (`provider_error`,
    `sample_missing`, `timed_out` si a los 30 min sigue sin terminar, en el barrido que ya
    existe). El prompt es el base + «Subject:» con solo texto de catálogo, nunca datos
    personales.
  - **Imágenes de referencia.** Se guardan (PNG/JPEG/WebP, ≤ 5 MB, hasta 4) pero
    **aún no se envían al proveedor** *(provisional)*.
  - **Coste.** Se registra en cada vista previa (`estimated_cost_usd`) y el panel suma el
    del mes. **No hay cuota de imágenes todavía** (NUTRI-058).
  - **Permisos.** Propietario (`configure_organization`; el staff en modo soporte actúa
    como propietario). Entrenador y asistente: 403; otra organización: 404. Staff: cualquier
    `Admin` gestiona los estilos globales. El propietario ve los globales activos en solo
    lectura. Sin API `/v1` (contrato §11).
  - **Pantallas.** Panel: Ajustes → «Estilos de imagen» (solo propietario),
    `/admin/panel/settings/image_styles` (lista con «Se usa ahora», coste del mes y
    tarjetas; nuevo; editar con vista previa que se refresca cada 3 s). Staff:
    `/admin/image_styles` (globales, mismas pantallas compartidas).
  - **Almacenamiento.** Active Storage en disco; en producción, un volumen de Kamal hasta
    tener un bucket S3 *(provisional)*. Worker de Sidekiq en producción para el job.


- **Hecho en NUTRI-058** (imágenes con IA de recetas y ejercicios; valores provisionales en
  `AUTOPILOT.md`, decisión en `context/decisions/item-images-drafts-and-usd-budget.md`):
  - **Sin API `/v1`.** Se genera y revisa solo desde `/admin`: panel «Imagen con IA» en la ficha
    de cada receta y ejercicio, acción por lotes «Generar imágenes de los que no tienen foto»
    en las listas (respeta los filtros) y pantalla «Borradores de imagen». Entrenador, propietario
    y asistente del panel (`/admin/panel/library/images`) y staff para el catálogo global
    (`/admin/item_images`). La app del deportista no cambia: ya pinta el `image_url`.
  - **Todo es borrador.** Cada resultado es una `image_generation` con `purpose: item` y
    `review_status: pending`; el elemento no cambia. **Aprobar** (quien puede editar ese
    elemento: el asistente no sobre uno publicado) guarda `image_url` permanente, `image_origin:
    "ai"` y el crédito «IA · proveedor modelo»; **Descartar** conserva la imagen que había.
    **Regenerar con una variación** añade una nota (hasta 200 caracteres) al prompt. También
    «Aprobar todos» y aprobar un lote.
  - **Estilo.** El que da `ImageStyle.effective_for` (el de la organización, si no el global);
    sin estilo no se genera.
  - **Lotes.** Máximo 50 por lote *(provisional)* y solo elementos sin foto y sin imagen en marcha
    ni borrador pendiente. Antes de confirmar se enseñan los que se generarán, el coste
    estimado y el presupuesto que queda.
  - **Presupuesto en dólares** *(provisional)*: 5,00 USD al mes por organización
    (`organizations.image_monthly_budget_usd`, o `IMAGES_MONTHLY_BUDGET_USD`), sumando lo
    encolado, en marcha y terminado del mes natural, vistas previas de estilos incluidas. Sin
    presupuesto no se encola nada (tampoco vistas previas). Es
    independiente de la cuota de tokens. El gasto se anota también en `ai_usages`
    (`image_generation_id`, 0 tokens). El staff no tiene límite.
  - **Reintentos.** Un fallo transitorio del proveedor se reintenta 2 veces (30 s); después, fallida.
  - **Tablas.** Columnas nuevas en `image_generations` (`purpose`, `batch_id`, `review_status`,
    `variation_note`, `attempts`, `reviewed_at`), `ai_usages.image_generation_id` y
    `organizations.image_monthly_budget_usd`. Detalle en `docs/02-datos/esquema-bd.md`.
  - Fuera de alcance: subir una imagen propia, editar o recortar, y enviar las imágenes de
    referencia del estilo al proveedor.

- **Hecho en NUTRI-103** (contraseña y cuenta del entrenador en la web; sin cambio en `/v1` ni
  migración; extiende `context/decisions/password-reset-link-to-app-web.md`):
  - **Recuperar la contraseña desde `/admin`.** `POST /admin/password` responde siempre lo
    mismo (303 a `/admin/sign_in` con un aviso neutro), exista o no el email, sea de staff, de
    miembro o solo de deportista. La búsqueda va en un job; mismos límites que en NUTRI-033
    (1 por minuto y cuenta, 10 por hora y IP). El staff sigue con el email de Devise; los miembros
    reciben un enlace a `/admin/reset_password?token=…`. Con la contraseña nueva se cierran sus
    sesiones y se vuelve al acceso: no entra solo. Un enlace caducado, usado o incompleto da
    «Este enlace ya no sirve».
  - **«Mi cuenta»** (`/admin/panel/account`, solo miembros; el staff en modo soporte vuelve al
    inicio): nombre, email (pide la contraseña actual), contraseña (cierra las otras sesiones y
    conserva la actual), fecha de aceptación de la política (`consented_at`, o «No consta») y
    descarga de datos en JSON. Cerrar la cuenta no tiene botón: se escribe al contacto de la
    política y el propietario cede antes la organización. El bloque de cuenta del menú enlaza aquí.
  - **Renombrar la organización** en Ajustes, solo el propietario (y el staff en modo soporte,
    auditado).
  - **Consentimiento.** Casilla obligatoria, validada en el servidor, en el alta de entrenador y
    en la invitación; una cuenta existente la ve solo si no tiene `consented_at`. La política se
    enlaza con `PRIVACY_POLICY_URL`.
  - Fuera de alcance: borrar la cuenta (NUTRI-034), verificar el email, una pantalla de cuenta
    para el staff y el enlace del email del deportista (sigue en la web de la app).

## Imágenes con API de pago *(default)*

- Adaptador `Images::Provider`. Implementaciones: **fal.ai** (por defecto: pago por
  imagen y modelos FLUX con LoRA de estilo) y **OpenAI Images**. Las claves van en
  variables de entorno (`FAL_KEY`, `OPENAI_API_KEY`). Hay un proveedor falso para test
  y desarrollo.
- **Panel de estilos** (`image_styles`): proveedor, modelo, prompt base, prompt
  negativo, encuadre (16:9 por defecto, `docs/08-diseno/imagenes.md`), imágenes de
  referencia, LoRA o URL de estilo, semilla y tipo de ítem (receta o ejercicio).
  Existe a dos niveles: global (staff, en el backoffice) y por organización (owner,
  en el panel). Incluye vista previa con un ítem de muestra.
- La generación es un job de Sidekiq. La imagen se guarda en Active Storage (disco en
  desarrollo, compatible con S3 en producción), entra como borrador junto al ítem y,
  al aprobarla, pasa a `image_url` con `image_origin: ai`.
- El coste y la cuota se registran igual que los de la IA de texto.

## Notificaciones

Avisos dentro de la app (NUTRI-029) más email (ActionMailer; `letter_opener` en
desarrollo). La push queda preparada pero aparcada hasta tener credenciales
(NUTRI-038). Cada usuario elige sus preferencias por tipo y canal. Eventos:

- Al cliente: plan asignado o actualizado, check-in pendiente, mensaje nuevo,
  comentario del entrenador.
- Al entrenador: check-in recibido, sesión completada u omitida, lesión reportada,
  cliente inactivo varios días, mensaje nuevo, invitación aceptada, generación de
  IA o imagen terminada.

## Documentación y manual de usuario

`docs/manual/` contiene el manual del **entrenador**, del **cliente** y del **staff**.
Las capturas se generan automáticamente con Playwright sobre la web de Expo y el
backoffice, usando los datos de demo, y se guardan en `docs/manual/img/`. Cada
ticket con interfaz actualiza su capítulo y regenera sus capturas. Esto es distinto
del manual interno del admin (NUTRI-040).

La herramienta es `tools/screenshots/run.sh` (NUTRI-063): la lista de pantallas vive en
`tools/screenshots/screens.json` y las cuentas de demo del manual las crea la propia
herramienta por la API hasta que existan los datos de demo oficiales (NUTRI-030 y
NUTRI-065).

## Fuera de alcance por ahora

- Cobro a entrenadores: hay planes por número de clientes, pero aparcado hasta tener
  Stripe (NUTRI-036 y NUTRI-062).
- Push real y publicación en las stores: necesitan credenciales (NUTRI-037 y
  NUTRI-038).
- Despliegue real a un VPS: la configuración se prepara (NUTRI-064), pero el
  despliegue necesita servidor y credenciales (NUTRI-031).

- **Hecho en NUTRI-039** (PDF del plan; decisión en `context/decisions/plan-pdf-with-prawn.md`):
  - **Exportar PDF** desde el calendario y la ficha del cliente: esta semana, 4 semanas o fechas
    (hasta 92 días), con entreno, dieta o ambos y la lista de la compra. Hasta 7 días sale al
    momento; más largo lo prepara un job y avisa con `plan_export_ready` (en el panel,
    email apagado). Se conserva 7 días. Permiso: `view_clients`, ayudante incluido.
  - **App del deportista:** «Abrir PDF de la semana» (web) o «Compartir PDF de la semana»
    (móvil) al final de Hoy, vía `GET /v1/plans/pdf` (máximo 7 días).
  - Las comidas con un alérgeno del cliente salen como «no incluida». Fuera de alcance: enviar
    el PDF por email, exportar bloques o plantillas y los pasos de preparación de las recetas.
