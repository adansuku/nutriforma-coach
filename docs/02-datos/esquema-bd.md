# Esquema de base de datos — MVP 1

Modelo de datos del MVP 1 de Nutriforma. **Stack cerrado:** PostgreSQL + Active Record (Rails 8) — ver `04-stack/stack-tecnologico.md`. Los identificadores son `uuid`. Las decisiones de modelado que originaban las "decisiones abiertas" están resueltas en `07-decisiones/decisiones-modelado.md` e integradas aquí.

> Convención de tipos (Postgres): `uuid`, `varchar`/`text` (string/text), `integer`, `numeric`/`float`, `date`, `timestamptz`, `jsonb`, y `varchar[]` para arrays (tags, alérgenos). Escalas subjetivas 1–5 como `integer` con validación de rango en el modelo.

## Dominios

1. **Perfil** — `USER`, `PROFILE`, `INJURY`
2. **Catálogos** — `SPORT`, `EXERCISE`, `RECIPE`, `FOOD`, `RECIPE_FOOD`
3. **Entrenamiento** — `TRAINING_PLAN`, `SESSION`, `SESSION_EXERCISE`, `GOAL`, `PHASE`
4. **Nutrición** — `NUTRITION_PLAN`, `MEAL`
5. **Seguimiento** — `CHECKIN`, `ADJUSTMENT`, `MEASUREMENT`, `SUBSTITUTION`, `COMPLETION`, `NOTICE`, `NOTIFICATION_PREFERENCE`, `NOTIFICATION_DELIVERY`
6. **Administración** — `ADMIN` (superadmin/staff interno; ver §Administración), `SUPPORT_EVENT` (auditoría del modo soporte, NUTRI-075)
7. **Plataforma del entrenador** (MVP 4, NUTRI-043/044/045/046/047) — `ORGANIZATION`, `MEMBERSHIP`, `INVITATION`, `COACH_CLIENT`, `COACH_CLIENT_ASSISTANT`, `CONVERSATION`, `MESSAGE` (NUTRI-060), `PLAN_EXPORT` (NUTRI-039), `LIBRARY_FAVORITE` (la biblioteca privada vive en las tablas de catálogo, ver §Biblioteca privada), `BLOCK`, `BLOCK_EXERCISE`, `BLOCK_RECIPE`, `BLOCK_SLOT` (bloques reutilizables)

### NOTICE
Aviso dentro de la app del deportista (NUTRI-029, tabla `notices`). Solo guarda el tipo y un payload; los textos viven en el cliente. Se crea con `Notices::Create`; desde NUTRI-059 el punto de emisión es `Notify`, que respeta las preferencias y envía además el email (y el gancho de push de NUTRI-038).

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| user_id | uuid | FK → USER, not null, `on_delete: cascade` |
| kind | varchar | not null: `plan_generated`, `checkin_processed`, `checkin_in_review`, `checkin_reviewed`, `plan_adjusted_injury`, `checkin_pending`; NUTRI-059: `plan_assigned`, `plan_updated`, `coach_comment`, `message_new` (deportista) y `checkin_received`, `session_completed`, `session_skipped`, `injury_reported`, `client_inactive`, `invitation_accepted`, `generation_done` (entrenador, que también es un `USER`) |
| payload | jsonb | not null, default `{}` |
| dedupe_key | varchar | null; único por `user_id` (índice `[user_id, dedupe_key]`): crear con la misma clave es idempotente |
| read_at | timestamptz | null = no leído (índice `[user_id, read_at]`) |
| created_at / updated_at | timestamptz | |

### NOTIFICATION_PREFERENCE
Preferencia de avisos de un usuario por tipo y canal (NUTRI-059, tabla `notification_preferences`). Solo se guarda lo que el usuario cambió; sin fila rige el valor por defecto de `NotificationCatalog`.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| user_id | uuid | FK → USER, not null, `on_delete: cascade` |
| kind | varchar | not null: un tipo de `NOTICE` o `daily_digest` |
| channel | varchar | not null: `in_app`, `email`, `push` |
| enabled | boolean | not null, default `true` |
| created_at / updated_at | timestamptz | |

Índice único `[user_id, kind, channel]`.

### NOTIFICATION_DELIVERY
Claves de deduplicación de avisos enviados por email o push **sin** aviso en la app (NUTRI-059, tabla `notification_deliveries`). Con el canal `in_app` activo, la fila de `NOTICE` ya recuerda la `dedupe_key`; si el usuario lo apaga no hay `NOTICE`, y esta tabla evita que `Notify` repita el email (p. ej. el de cliente inactivo cada día). Solo la escribe `Notify`.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| user_id | uuid | FK → USER, not null, `on_delete: cascade` |
| dedupe_key | varchar | not null |
| created_at | timestamptz | |

Índice único `[user_id, dedupe_key]`.

### SESSION_FEEDBACK
Valoración del deportista sobre una sesión de su plan (NUTRI-054, tabla `session_feedbacks`). «Hecha» no vive aquí: es la `COMPLETION` de la sesión. Una sesión está **omitida** cuando `skipped` es true y no está completada. Como en `COMPLETION`, `session_id` **no tiene FK**, para que la fila sobreviva a la regeneración del plan.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| user_id | uuid | FK → USER, not null (se borra con el usuario) |
| session_id | uuid | not null, sin FK |
| plan_id | uuid | training_plan_id de la sesión, not null, sin FK |
| skipped | boolean | not null, default false |
| rpe | integer | null; 1 a 10 (restricción `session_feedbacks_rpe_range`) |
| comment | text | null; máx. 1000 |
| created_at / updated_at | timestamptz | |

Índice único `[user_id, session_id]`.

Reglas: completar la sesión por cualquier vía pone `skipped` a false; quitarle la `COMPLETION` borra el `rpe` y conserva el comentario; omitirla borra la `COMPLETION` de la sesión (las marcas de ejercicios se quedan). Una sesión omitida no queda protegida cuando el entrenador reemplaza (solo lo completado).

### CONVERSATION
Conversación 1:1 de un vínculo entrenador ↔ cliente (NUTRI-060, tabla `conversations`). Una por `COACH_CLIENT`; al archivar el vínculo queda como histórico de solo lectura. El «leído» es una marca de tiempo por lado: un mensaje está leído si es anterior a ella.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| coach_client_id | uuid | FK → COACH_CLIENT, not null, único, `on_delete: cascade` |
| last_message_at | timestamptz | null hasta el primer mensaje |
| coach_read_at | timestamptz | null; lado entrenador (owner/coach comparten la marca) |
| client_read_at | timestamptz | null; lado cliente |
| created_at / updated_at | timestamptz | |

### MESSAGE
Mensaje de una conversación (NUTRI-060, tabla `messages`, sin `updated_at`: no se edita). Un ancla opcional a una sesión **o** una comida del plan del cliente, validada en `Messages::Send`.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| conversation_id | uuid | FK → CONVERSATION, not null, `on_delete: cascade` |
| sender_id | uuid | FK → USER, not null, `on_delete: cascade` |
| body | text | not null; máx. 2000 |
| image_url | varchar | null; solo `https` (provisional hasta que haya almacenamiento) |
| session_id | uuid | FK → SESSION, null, `on_delete: nullify` |
| meal_id | uuid | FK → MEAL, null, `on_delete: nullify` |
| created_at | timestamptz | not null |

Índice `[conversation_id, created_at]`.

## Relaciones

- `USER` 1—1 `PROFILE`
- `PROFILE` 1—N `INJURY`, `GOAL`
- `GOAL` 1—N `PHASE`
- `USER` 1—N `TRAINING_PLAN`, `NUTRITION_PLAN`, `CHECKIN`, `MEASUREMENT`, `SUBSTITUTION`, `COMPLETION`
- `CHECKIN` 1—0..1 `ADJUSTMENT` y 1—0..1 `CHECKIN_REVIEW` (NUTRI-061: N—1 `COACH_CLIENT`, N—0..1 `USER` como `decided_by`, N—0..1 `CALENDAR_OPERATION`)
- `TRAINING_PLAN` N—1 `PHASE` (opcional)
- `TRAINING_PLAN` 1—N `SESSION`
- `SESSION` N—N `EXERCISE` (a través de `SESSION_EXERCISE`)
- `RECIPE` N—N `FOOD` (a través de `RECIPE_FOOD`)
- `PROFILE.sport` y `EXERCISE.sport` → `SPORT.key` (referencia por clave validada en el modelo, sin FK)
- `NUTRITION_PLAN` 1—N `MEAL`
- `MEAL` N—1 `RECIPE`
- `CHECKIN` 1—0..1 `ADJUSTMENT`
- `SUBSTITUTION` N—1 `USER` (evento de sustitución de ejercicio o comida)
- `COMPLETION` N—1 `USER` (evento de "marcar como hecho" un ejercicio, una sesión o una comida; sin FK a la fila del plan)
- `NOTICE` N—1 `USER` (NUTRI-029; avisos en la app, se borran con el usuario)
- `NOTIFICATION_PREFERENCE` N—1 `USER` (NUTRI-059; se borran con el usuario)
- `NOTIFICATION_DELIVERY` N—1 `USER` (NUTRI-059; se borran con el usuario)
- `SESSION_FEEDBACK` N—1 `USER` (NUTRI-054; una por sesión, sin FK a la fila del plan)
- `ORGANIZATION` N—N `USER` (a través de `MEMBERSHIP`, con rol `owner` / `coach` / `assistant`; una membresía por usuario y organización)
- `ORGANIZATION` 1—N `INVITATION`
- `INVITATION` N—0..1 `USER` como `invited_by` (quien invita; nulo si fue el staff en modo soporte, NUTRI-075) y N—0..1 `USER` como `accepted_by` (quien la aceptó)
- `ORGANIZATION` 1—N `COACH_CLIENT` (NUTRI-044): N—1 `USER` como `coach`, N—0..1 `USER` como `client` (nulo mientras es invitación) y N—0..1 `USER` como `invited_by`. Un `USER` tiene como mucho un `COACH_CLIENT` `active` como cliente
- `COACH_CLIENT` 1—0..1 `CONVERSATION` (NUTRI-060) 1—N `MESSAGE`, cada uno N—1 `USER` como `sender` y N—0..1 `SESSION` / `MEAL` como ancla
- `COACH_CLIENT` 1—N `PLAN_EXPORT` (NUTRI-039; se borran con el vínculo) y cada una N—0..1 `USER` como `requested_by`
- `COACH_CLIENT` N—N `USER` como asistentes (a través de `COACH_CLIENT_ASSISTANT`)
- `ORGANIZATION` 1—N `EXERCISE`, `RECIPE`, `FOOD` (NUTRI-045, opcional: `organization_id` nulo = catálogo global). Cada uno N—0..1 `USER` como `created_by` y apunta opcionalmente a su original con `copied_from_id` (sin FK)
- `USER` 1—N `LIBRARY_FAVORITE` → `EXERCISE` / `RECIPE` / `FOOD` (polimórfica: `item_type` + `item_id`, sin FK)
- `ORGANIZATION` 1—N `BLOCK` (NUTRI-046, opcional desde NUTRI-114: `organization_id` nulo = plantilla global de Nutriforma, de solo lectura para las organizaciones). `BLOCK` N—0..1 `USER` como `created_by`; `copied_from_id` (original de un duplicado) y `source_session_id` (sesión del plan de origen) sin FK
- `BLOCK` (sesión) N—N `EXERCISE` (a través de `BLOCK_EXERCISE`, con la pauta)
- `BLOCK` (comida o día de nutrición) N—N `RECIPE` (a través de `BLOCK_RECIPE`, con raciones, tipo de comida y hora; NUTRI-047)
- `BLOCK` (semana, programa o semana de nutrición) N—N `BLOCK` (a través de `BLOCK_SLOT`: padre → hijo en un `day_offset`). La composición es por referencia y forma un grafo sin ciclos de hasta 4 niveles
- `TRAINING_PLAN`, `NUTRITION_PLAN`, `SESSION` y `MEAL` N—0..1 `BLOCK` como `source_block` (NUTRI-048: el bloque del que se copiaron; `on_delete: nullify`)
- `SUPPORT_EVENT` N—1 `ADMIN` y N—1 `ORGANIZATION` (NUTRI-075: auditoría del modo soporte; el recurso tocado va en `resource_type` + `resource_id`, sin FK)
- `IMAGE_STYLE` N—0..1 `ORGANIZATION` (null = global) y 1—N `IMAGE_GENERATION` (NUTRI-057); `IMAGE_GENERATION` N—1 `RECIPE`/`EXERCISE` como `sample` (polimórfica, sin FK)
- `ORGANIZATION` 1—N `CALENDAR_OPERATION` (NUTRI-048): N—1 `USER` como `client`, N—0..1 `USER` como `performed_by`, N—0..1 `BLOCK` y N—0..1 `CALENDAR_OPERATION` como `reapplied_from`. `SESSION` y `MEAL` N—0..1 `CALENDAR_OPERATION` (la operación que las escribió)

## Entidades

### USER
Cuenta y acceso. Separada del perfil a propósito: el perfil evoluciona sin tocar la cuenta.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| email | string | único |
| name | string | |
| role | string | athlete / coach, not null, default athlete, con índice (NUTRI-043). Tipo de cuenta: `coach` es una cuenta profesional (se registró como entrenador o aceptó una invitación). Los roles dentro de un negocio viven en `MEMBERSHIP` |
| subscription | string | free / pro / elite |
| consented_at | timestamp | nullable (NUTRI-034). Cuándo aceptó la política de privacidad al registrarse en la API o en las altas web de `/admin` (alta de entrenador e invitación, NUTRI-103); una cuenta existente que acepta una invitación lo rellena si estaba vacío. Las cuentas anteriores no lo tienen |
| disclaimer_version | int | nullable (NUTRI-034). Versión del aviso médico aceptado (sincronizada desde la app, NUTRI-035) |
| disclaimer_accepted_at | timestamp | nullable (NUTRI-034). Fecha de aceptación del aviso médico |
| created_at | timestamp | |

**Borrado de cuenta (NUTRI-034).** `DELETE /users/me` borra el `USER` de forma
física, en una transacción, y con él todo lo que depende: perfil (lesiones,
objetivos, fases), planes (sesiones, ejercicios, comidas), check-ins (ajuste y
revisión), medidas, sustituciones, completados, feedback, avisos, preferencias y
entregas de notificación, favoritos, membresías, vínculos como entrenador o
cliente (con su conversación y mensajes), asistencias, invitaciones enviadas y
mensajes escritos. Lo que el usuario solo creó (ejercicios, recetas, alimentos,
bloques, estilos de imagen, generaciones de IA/imagen, operaciones de calendario
que ejecutó, invitaciones enviadas como invitador de un vínculo) conserva su fila
con la referencia a `NULL`. También se borran las copias de su nombre o email en
filas ajenas: la invitación de miembro que aceptó y los avisos a sus entrenadores. Un spec recorre todas las FK hacia
`users` y comprueba que no quedan filas ni huérfanos.

### PROFILE
Datos del formulario inicial. Base de toda la personalización.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| user_id | uuid | FK → USER |
| age | int | |
| sex | string | |
| weight | float | kg |
| height | float | cm |
| body_fat_pct | float | opcional |
| goal | string | lose_fat / strength / performance / health / rehab |
| sport | string | `key` activa de `SPORT` (o null). Se aceptan deportes no `engine_supported`; sin entrenador activo el motor genera un plan general de fuerza (PROVISIONAL, NUTRI-108), con entrenador no genera su entreno |
| level | string | beginner / intermediate / advanced |
| days_per_week | int | días que puede entrenar |
| session_minutes | int | minutos por sesión |
| equipment | string | home / gym |
| diet_prefs | string[] | valores cerrados: vegetarian, vegan, gluten_free, lactose_free (NUTRI-022) |
| allergies | string[] | valores cerrados: huevo, lactosa, frutos_secos, marisco, gluten (NUTRI-022) |
| food_aversions | text | texto libre, nullable, máx. 1000 caracteres (provisional); blanco se guarda como null. Aversiones declaradas por el deportista; no filtra el generador (NUTRI-041) |
| secondary_goal | text | texto libre, nullable, máx. 120 caracteres (`validacion-experto.md` §4); blanco se guarda como null. Objetivo secundario declarado, independiente de `goal`; no filtra el generador (NUTRI-042) |
| meal_times | jsonb | default `{}`, not null. Solo los cambios del usuario al horario de comidas: `{ "dinner": "20:30" }`. Claves ∈ `MEAL.type`, horas `HH:MM` 00:00–23:59. La API devuelve el horario completo (`Meal::DEFAULT_TIMES` provisional — breakfast 08:00, lunch 14:00, snack 17:30, dinner 21:00 — más estos cambios) (NUTRI-023) |

### INJURY
Lesiones o limitaciones del usuario. Condicionan la selección de ejercicios.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| profile_id | uuid | FK → PROFILE |
| area | string | rodilla, hombro, lumbar… |
| note | string | descripción |

### GOAL
Objetivo puntual con meta y fecha (p. ej. "10K el 30/08"), distinto de
`PROFILE.goal` (enum permanente, sin fecha — sigue siendo el caso por
defecto). Un perfil puede tener cero o varios `GOAL`. Ver
`docs/10-decision-objetivos/coach-semanal-vs-planificador-meta.md` para
el contexto de producto. Al crearse o cambiar `target_date`/`event_type`,
el servidor calcula y persiste automáticamente sus `PHASE` (NUTRI-013,
`Rules::PhaseAssigner`) y expone un aviso de viabilidad (`Rules::
ViabilityCheck`) — provisional, pendiente de validar por el experto (ver
`context/decisions/`).

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| profile_id | uuid | FK → PROFILE |
| event_type | string | tipo de evento (10k, maratón, triatlón…), libre — cualquier deporte desde el día uno |
| target_date | date | fecha objetivo, obligatoria |
| target_metric | string | meta libre (p. ej. "sub-50min") |
| starting_level | string | nivel/ritmo de partida |
| priority | integer | prioridad si hay varios objetivos activos |
| status | string | active / completed / abandoned |

### PHASE
Fase del macrociclo de un `GOAL` (base / build / peak / taper). Calculada
automáticamente hacia atrás desde `GOAL.target_date` por
`Rules::PhaseAssigner` (NUTRI-013); reparto de semanas y parámetros por
fase son valores provisionales pendientes de validar por el experto.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| goal_id | uuid | FK → GOAL |
| phase_type | string | base / build / peak / taper |
| starts_on | date | la primera fase empieza el día en que se calculan |
| ends_on | date | |
| volume_multiplier | float | parámetro de volumen de la fase |
| intensity_note | string | parámetro de intensidad (texto libre por ahora) |
| carb_band | string | banda de carbohidratos objetivo de la fase |

> **Trazabilidad IA (catálogos):** `EXERCISE`, `RECIPE` y `FOOD` incluyen `status` (draft / published) y `ai_origin` (jsonb; null si es manual). Desde NUTRI-055, `ai_origin = { generation_id, model, prompt_version, generated_at }` y apunta a `AI_GENERATION`. El generador del usuario **solo lee contenido global `published`** (NUTRI-045: nunca la biblioteca privada de una organización). El contenido creado o enriquecido por IA (MVP 3) entra como `draft` con `ai_origin` informado y requiere aprobación humana (el entrenador en su biblioteca, el staff en `/admin/ai_review`) para pasar a `published`. Ver `04-stack/` §IA generativa de catálogo.

> **Biblioteca privada (NUTRI-045):** la biblioteca de cada organización vive en las **mismas tablas** `EXERCISE`, `RECIPE` y `FOOD`, con tres columnas comunes:
>
> | Campo | Tipo | Notas |
> |---|---|---|
> | organization_id | uuid | FK → ORGANIZATION, null, con índice. **Nulo = catálogo global**; con valor, elemento privado de esa organización. Todas las filas anteriores quedan globales |
> | created_by_id | uuid | FK → USER, null, con índice, `on_delete: nullify`. Quién lo creó (decide quién puede publicarlo o borrarlo) |
> | copied_from_id | uuid | null, **sin FK** a propósito: el original de un duplicado puede borrarse después |
>
> - Scopes de `Catalogable`: `global` (`organization_id IS NULL`) y `library_for(org)` = global `published` ∪ todo lo de `org` (borradores incluidos).
> - **Toda lectura de cara al deportista va por `global`**: generadores, `GET /exercises`, `GET /recipes`, sustituciones, listados/búsqueda/contadores del backoffice y `lib/tasks/catalog.rake`. Lo protegen specs de regresión. Decisión en `context/decisions/library-on-catalog-tables.md`.
> - **Macros de las recetas privadas:** se calculan siempre desde sus ingredientes con el PORO `Nutrition::RecipeMacros`: por ración = Σ(valor del alimento por 100 g × `quantity_g` / 100) / `base_servings` (valores nulos cuentan 0; `kcal` entero, gramos con un decimal). Se recalculan al guardar la receta y cuando cambian los valores por 100 g de uno de sus alimentos. Las recetas **globales** conservan sus macros introducidos a mano.
> - Los alimentos privados tienen `source: own` y sus `allergens` solo admiten los valores cerrados de `Profile::ALLERGIES` (`huevo`, `lactosa`, `frutos_secos`, `marisco`, `gluten`).

### SPORT
Catálogo de deportes (NUTRI-049), fuente de verdad de `PROFILE.sport` y
`EXERCISE.sport`. Datos base en `config/sports.yml`, sincronizados por
`SportCatalog.sync!` (`catalog:sports`, upsert por `key`, nunca borra). La
migración inserta además las 10 claves originales (`gym`, de NUTRI-115, entra solo por `catalog:sports`, sin migración) con `engine_supported` para que la
validación funcione tras `db:prepare`. Nombres y etiquetas vía i18n
(`sports.names.<key>`, `sports.session_types.<k>`, `sports.metrics.<k>`), no en BD.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| key | string | único, snake_case: gym (Gimnasio, primero) / trail / road (running) / strength / boxing / padel / hyrox / crossfit / cycling / swimming / general |
| icon | string | nombre de glifo Ionicons |
| session_types | string[] | ⊆ vocabulario cerrado `Sport::SESSION_TYPES` (run, run_quality, long_run, bag_work, match, wod, ride, swim…) |
| metrics | string[] | ⊆ vocabulario cerrado `Sport::METRICS` (sets, reps, weight_kg, rir, rpe, rounds, work_seconds, rest_seconds, duration_minutes, distance_m, elevation_gain_m, pace, heart_rate_zone, power_watts) |
| engine_supported | boolean | el motor del MVP 1 tiene reglas propias para este deporte (solo gym, trail, road, strength; `gym` se planifica como `strength`) |
| position | integer | orden de presentación |
| active | boolean | solo los activos se ofrecen y validan valores nuevos |

### EXERCISE
Catálogo (biblioteca) de ejercicios. Se rellena una vez; el generador tira de aquí.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| name | string | |
| type | string | strength / cardio / mobility / technique |
| muscle_group | string | grupo muscular / patrón |
| equipment | string | material necesario |
| sport | string | `key` activa de `SPORT` (o null). El motor solo usa ejercicios sin deporte, `general` o de deportes `engine_supported` |
| metrics | string[] | cómo se pauta (p. ej. boxeo: rounds, work_seconds, rest_seconds); ⊆ `metrics` de su deporte; default `[]` |
| level | string | beginner / intermediate / advanced |
| video_url | string | demostración |
| instructions | text, nullable | pasos del ejercicio, uno por línea (NUTRI-026) |
| image_url | string | imagen del ejercicio (generada por IA con plantilla de marca; ver §Imágenes) |
| status | string | draft / published (el generador solo usa `published`) |
| ai_origin | jsonb | null si es manual; si lo generó IA: `{ generation_id, model, prompt_version, generated_at }` |
| engine_candidate | boolean | not null, default true (NUTRI-114). El motor (`GenerateTrainingPlan`) solo prescribe los que son `true`. Los ejercicios de `backend/db/catalog/exercises/*.yml` nacen en `false` (contenido sin validar) |

Los ejercicios por deporte (NUTRI-114) viven en `backend/db/catalog/exercises/*.yml` y los carga `catalog:exercises` (`Catalog::ExerciseLoader`), identificados por su nombre global: los atributos del fichero mandan, los pasos solo se rellenan si están vacíos, y `status` y `engine_candidate` solo se fijan al crear. Nunca se borra lo que sale de los ficheros.

### RECIPE
Catálogo de recetas. **Se compone de `FOOD`s** (ver decisión 1). El generador del MVP 1 trabaja a nivel receta usando los macros cacheados; el dato granular queda para MVP 3-4.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| name | string | |
| base_servings | int | para cuántas raciones están las cantidades de ingredientes |
| instructions | text | opcional |
| kcal | int | **caché** por ración (calculado desde ingredientes; desnormalizado a propósito). Globales: a mano; privadas: calculado por `Nutrition::RecipeMacros` (NUTRI-045) |
| protein | float | g, caché |
| carbs | float | g, caché |
| fat | float | g, caché |
| fiber_g | float | g/ración — habilita métricas de microbiota |
| plant_species | jsonb/array | vegetales distintos que aporta (contador de diversidad) |
| tags | string[] | vegetarian / gluten_free / lactose_free / fermented / high_fiber / prebiotic / polyphenols / plant_diversity / … (derivadas de alimentos + curación). Franja (NUTRI-052): `breakfast` / `lunch` / `dinner` / `snack` (`Recipe::MEAL_TAGS`); una receta sin ninguna encaja en cualquier franja |
| image_url | string | imagen del plato (generada por IA con plantilla de marca; ver §Imágenes) |
| status | string | draft / published (el generador solo usa `published`) |
| ai_origin | jsonb | null si es manual; metadatos si la generó/enriqueció IA |

### FOOD
Catálogo base de alimentos con macros por 100 g. Catálogo propio y curado (sembrado de USDA/CC0 + BEDCA). Ver decisión 1.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| name | string | |
| source | string | usda / bedca / off / own |
| source_ref | string | id externo (fdcId, código BEDCA, barcode) para trazabilidad |
| kcal_100g | float | |
| protein_100g | float | g |
| carbs_100g | float | g |
| fat_100g | float | g |
| fiber_100g | float | g (opcional; útil para microbiota) |
| allergens | string[] | gluten, lactosa, frutos_secos… |
| tags | string[] | vegetarian, vegano… |
| household_unit | string | "1 huevo = 60 g", opcional (mejora UX) |
| status | string | draft / published |
| ai_origin | jsonb | null si es manual; metadatos si lo enriqueció IA |

### RECIPE_FOOD
Tabla intermedia N-N entre receta y alimento, con la cantidad de cada ingrediente.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| recipe_id | uuid | FK → RECIPE |
| food_id | uuid | FK → FOOD |
| quantity_g | float | gramos del alimento en la receta |
| note | string | "opcional", "al gusto" |

Regla (NUTRI-045): el alimento debe ser global o de la misma organización que la receta; una receta global solo usa alimentos globales. Nunca un alimento privado de otra organización. Un alimento en uso por alguna receta no se puede borrar.

### TRAINING_PLAN
Plan de entrenamiento generado por semana. Se regenera tras el check-in.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| user_id | uuid | FK → USER |
| phase_id | uuid | FK → PHASE, **opcional**. `NULL` = modo actual sin fecha (comportamiento sin cambios); no-nulo = el plan semanal es un microciclo de esa fase |
| starts_on | date | inicio de la semana (día 1 del plan): "hoy" en la zona `X-Time-Zone` de la petición al generar, (los jobs heredan la de la petición que los encola; sin petición, la de la app) (NUTRI-023). La semana es `starts_on..starts_on+6` |
| week | int | número de semana. En un plan creado por el calendario del entrenador es un ordinal de creación: `max(week) + 1` de los planes del usuario (NUTRI-048) |
| status | string | active / completed / draft |
| origin | string | not null, default `engine` (NUTRI-048). Quién escribió el plan: `engine` (motor; todos los planes anteriores), `coach` (calendario del entrenador) o `ai` (reservado) |
| source_block_id | uuid | FK → BLOCK, null, `on_delete: nullify` (NUTRI-048): el bloque aplicado que creó el plan |

Orden del listado del usuario (NUTRI-048, `PlanListOrder`, igual en `NUTRITION_PLAN`): primero los planes ya empezados (`starts_on <= hoy` o sin `starts_on`), el más reciente primero, y después los próximos, el más cercano primero. Para un usuario con solo planes del motor el orden no cambia (`week desc`).

### SESSION
Sesión (día) dentro de un plan de entreno.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| plan_id | uuid | FK → TRAINING_PLAN |
| day | int | 1-7 |
| type | string | motor: strength / run / run_quality / mixed / rest; una sesión del entrenador admite además los `session_types` de cualquier deporte (`Session::ALL_TYPES`, NUTRI-048) |
| duration_minutes | int | |
| name | string | null, máx. 120 (NUTRI-048: el nombre del bloque de sesión) |
| sport | string | null; `key` de `SPORT` (NUTRI-048) |
| notes | text | máx. 2000 (NUTRI-048: la descripción del bloque) |
| position | integer | not null, default 0. Orden dentro del día: un entrenador puede poner varias sesiones en un día (NUTRI-048) |
| origin | string | not null, default `engine`; como `TRAINING_PLAN.origin` (NUTRI-048) |
| source_block_id | uuid | FK → BLOCK, null, `on_delete: nullify`: el bloque de sesión copiado (NUTRI-048) |
| calendar_operation_id | uuid | FK → CALENDAR_OPERATION, null, `on_delete: nullify`: la operación que la escribió (NUTRI-048) |
| allow_substitutions | boolean | not null, default true (NUTRI-054): si el cliente puede cambiar los ejercicios de la sesión. `true` mantiene el comportamiento anterior (provisional) |

### SESSION_EXERCISE
Tabla intermedia N-N entre sesión y ejercicio, con la prescripción concreta.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| session_id | uuid | FK → SESSION |
| exercise_id | uuid | FK → EXERCISE |
| sets | int | |
| reps | string | "8-10", "30s"… |
| rpe | int | esfuerzo objetivo |
| rest_seconds | int | |
| position | int | orden en la sesión |
| duration_seconds | int | ≥ 0, opcional (NUTRI-048) |
| distance_m | int | ≥ 0, opcional (NUTRI-048) |
| rounds | int | ≥ 0, opcional (NUTRI-048) |
| intensity | string | máx. 60 (NUTRI-048) |
| notes | text | máx. 1000 (NUTRI-048) |
| metrics | jsonb | not null, default `{}` (NUTRI-048): métricas del deporte, como `BLOCK_EXERCISE.metrics` |

Las columnas de NUTRI-048 son las mismas de `BLOCK_EXERCISE`: un bloque se copia al plan sin perder nada. El `rpe` de la copia sale de `metrics.rpe` cuando es un número.

### NUTRITION_PLAN
Plan nutricional generado por semana, con los objetivos calóricos.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| user_id | uuid | FK → USER |
| starts_on | date | |
| week | int | |
| target_kcal | int | objetivo diario |
| protein | float | g objetivo |
| carbs | float | g objetivo |
| fat | float | g objetivo |
| origin | string | not null, default `engine`; como `TRAINING_PLAN.origin` (NUTRI-048) |
| source_block_id | uuid | FK → BLOCK, null, `on_delete: nullify` (NUTRI-048) |

Un plan que crea el calendario del entrenador (NUTRI-048) copia los objetivos del último plan de nutrición del cliente; si no hay, usa los del motor para su perfil; si el perfil no basta, quedan a `null`. Un borrador del motor (`engine-draft`) trae los suyos.

### MEAL
Comida concreta dentro de un plan de nutrición, asociada a una receta.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| nutrition_plan_id | uuid | FK → NUTRITION_PLAN |
| recipe_id | uuid | FK → RECIPE |
| day | int | 1-7 |
| type | string | breakfast / lunch / dinner / snack |
| servings | float | default 1.0; permite escalar (1.5 raciones) para cuadrar kcal |
| time | string | null; `HH:MM` (NUTRI-048). Hora propia de la comida (la de la fila del bloque); si es nula, manda `PROFILE.meal_times` |
| notes | text | máx. 1000 (NUTRI-048) |
| position | integer | not null, default 0. Orden dentro del día (NUTRI-048) |
| origin | string | not null, default `engine`; como `TRAINING_PLAN.origin` (NUTRI-048) |
| source_block_id | uuid | FK → BLOCK, null, `on_delete: nullify`: el bloque de comida o día de nutrición copiado (NUTRI-048) |
| calendar_operation_id | uuid | FK → CALENDAR_OPERATION, null, `on_delete: nullify` (NUTRI-048) |
| allow_substitutions | boolean | not null, default true (NUTRI-054): si el cliente puede cambiar la receta |

La fecha de una comida no se guarda: sale de
`NUTRITION_PLAN.starts_on + (day - 1)`; la hora es su `time` o, si es nula,
la de `PROFILE.meal_times` (NUTRI-023, ver `Rules::PlanCalendar`). Igual para
`SESSION`: su fecha es `TRAINING_PLAN.starts_on + (day - 1)`; un día 1–7 sin
sesión es descanso.

### CHECKIN
Feedback semanal del usuario. Entrada del motor de ajuste. **6 campos obligatorios + bloque opcional** (ver decisión 2). Los obligatorios se pre-rellenan para bajar la fricción (`weight` desde la última `MEASUREMENT`, `workouts_done` calculado por el sistema).

| Campo | Tipo | Oblig. | Notas |
|---|---|---|---|
| id | uuid | — | PK |
| user_id | uuid | — | FK → USER |
| week | int | — | |
| date | date | — | |
| weight | float | ✔ | kg (pre-rellenado) |
| energy | int | ✔ | escala 1-5 |
| hunger | int | ✔ | escala 1-5 |
| sleep | int | ✔ | escala 1-5 |
| adherence | int | ✔ | escala 1-5 (no %) |
| workouts_done | int | ✔ | pre-calculado por el sistema, el usuario confirma |
| digest_bloating | int | opcional | 0-3 (nada/leve/moderada/fuerte) — señal microbiota |
| digest_transit | int | opcional | 1-7 (escala de Bristol) — señal microbiota |
| rpe | int | opcional | esfuerzo medio 1-10 |
| performance | int | opcional | escala 1-5 |
| discomfort | string | opcional | texto corto o zona |
| extras | jsonb | opcional | válvula de escape para nuevas señales (ánimo, estrés…) sin migración |

> El campo genérico `digestion` del modelo original se sustituye por `digest_bloating` + `digest_transit`. Las medidas corporales salen del check-in y van a `MEASUREMENT` (cadencia mensual). Ver `06-microbiota/enfoque-microbiota.md`.

### ADJUSTMENT
Registro de lo que el motor de reglas cambió tras un check-in. Útil para histórico y depuración.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| checkin_id | uuid | FK → CHECKIN |
| date | date | |
| delta_kcal | int | cambio de calorías |
| delta_volume | float | cambio de volumen de entreno |
| notes | string | motivo del ajuste |

Con entrenador (NUTRI-061) la fila solo se crea cuando aplica o modifica la
revisión (con propuesta del motor o valores distintos de cero): `ADJUSTMENT`
sigue significando «cambio aplicado». En una modificación lleva los valores del
entrenador.

### CHECKIN_REVIEW
Revisión del entrenador de un check-in de su cliente (NUTRI-061). Una por
check-in enviado con un vínculo activo.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| checkin_id | uuid | FK → CHECKIN, not null, único, `on_delete: cascade` |
| coach_client_id | uuid | FK → COACH_CLIENT, not null, `on_delete: cascade` |
| status | string | not null, default `proposed`; `proposed` / `applied` / `modified` / `discarded` / `superseded` (check constraint) |
| rule | string | null; propuesta del motor (null = no propone nada) |
| delta_kcal | int | not null, default 0; propuesta, puntos porcentuales |
| delta_volume | float | not null, default 0; propuesta, fracción |
| notes | text | null; nota del motor |
| comment | text | null; comentario al cliente (máx. 1000) |
| decided_at | timestamptz | null |
| decided_by_id | uuid | FK → USER, null, `on_delete: nullify` (null: soporte o descarte al desvincular) |
| calendar_operation_id | uuid | FK → CALENDAR_OPERATION, null, `on_delete: nullify` |
| created_at / updated_at | timestamptz | |

Índices: `checkin_id` (único), `[coach_client_id, status]`, `decided_by_id`,
`calendar_operation_id`. Los valores finales aplicados están en `ADJUSTMENT`.
Un check-in nuevo marca `superseded` las revisiones pendientes anteriores del
cliente (una pendiente como mucho).

### MEASUREMENT
Registro de medidas corporales y fotos de progreso.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| user_id | uuid | FK → USER |
| date | date | |
| weight | float | kg |
| body_fat_pct | float | |
| measurements | jsonb | cintura, cadera, brazo… |
| photo_url | string | vía Active Storage (URL firmada) |

### SUBSTITUTION
Evento append-only cada vez que el usuario (o el sistema) sustituye un ejercicio o una comida. La fila del plan se sobrescribe; este registro conserva la señal (ver decisión 3).

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| user_id | uuid | FK → USER |
| type | string | exercise / meal |
| entity_id | uuid | session_exercise_id o meal_id afectada |
| original_id | uuid | exercise_id o recipe_id que se quitó |
| new_id | uuid | el que entró |
| reason | string | opcional (enum): disliked / no_equipment / injury / missing_ingredients / no_time / other |
| source | string | user / system |
| created_at | timestamptz | |

### COMPLETION
Evento de cumplimiento (NUTRI-024): el usuario marca como hecho un ejercicio, una sesión o una comida de su plan. Es una tabla de eventos y no una columna `completed_at` en las filas del plan porque el plan se **regenera in situ** (`sessions`/`meals` se borran y se recrean para la misma semana): el evento sobrevive a la regeneración. Por eso `entity_id` **no tiene FK**. Una fila por `(user_id, kind, entity_id)`: marcar es idempotente y desmarcar **borra** la fila (el estado vigente es la verdad; el histórico que se protege es el de la regeneración).

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| user_id | uuid | FK → USER, not null |
| kind | string | exercise / session / meal, not null |
| entity_id | uuid | session_exercise_id / session_id / meal_id marcada (sin FK), not null |
| plan_id | uuid | training_plan_id o nutrition_plan_id de la fila, not null (sin FK) |
| week | integer | semana del plan al marcar |
| day | integer | día del plan (1–7) al marcar |
| catalog_id | uuid | exercise_id o recipe_id en el momento de marcar (señal para la IA del MVP 3); nulo en sesiones |
| source | string | user / auto (default user). `auto`: sesión completada al marcar su último ejercicio pendiente |
| kcal | integer | snapshot de la comida: `recipe.kcal × servings` (solo `meal`) |
| protein / carbs / fat | float | snapshot de macros × servings (solo `meal`) |
| completed_at | timestamptz | not null |
| created_at / updated_at | timestamptz | |

Índices: único `[user_id, kind, entity_id]` (idempotencia) y `[user_id, plan_id]` (detalle del plan y `workouts_done`).

Reglas de sesión: marcar el último ejercicio pendiente crea la `COMPLETION` de la sesión con `source: auto`; desmarcar un ejercicio solo borra la de la sesión si era `auto` (una sesión marcada a mano sigue hecha); marcar la sesión a mano no marca sus ejercicios. El snapshot de macros es histórico estable; el "consumido del día" que ve el usuario se calcula sobre la receta **vigente** de las comidas marcadas del plan actual.

### ORGANIZATION
Negocio del entrenador (NUTRI-043). Un entrenador autónomo es una organización de una persona (se crea al registrarse con `role: coach`); un club o estudio tiene varios miembros. Ver `11-plataforma-entrenador/vision.md`.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| name | string | not null, máx. 120 caracteres. Por defecto «Organización de <nombre o email>». Búsqueda sin acentos ni mayúsculas (`unaccent`) en el backoffice |
| ai_monthly_token_limit | integer | nullable (NUTRI-055). Cuota mensual de tokens de IA (entrada + salida); null → el valor por defecto de `config/ai.yml` (`AI_MONTHLY_TOKEN_LIMIT`, 2 000 000, provisional) |
| image_monthly_budget_usd | decimal(10,2) | nullable (NUTRI-058). Presupuesto mensual de imágenes con IA en **dólares** (no tokens); null → `monthly_budget_usd` de `config/images.yml` (`IMAGES_MONTHLY_BUDGET_USD`, 5,00, provisional). El staff y el catálogo global no tienen límite |
| created_at / updated_at | timestamptz | |

### MEMBERSHIP
Rol de un usuario dentro de una organización (NUTRI-043). Qué puede hacer cada rol **no** está en la tabla sino en la matriz de permisos `Organizations::PermissionMatrix` (PORO; `context/decisions/permission-matrix-single-poro.md`).

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| organization_id | uuid | FK → ORGANIZATION, not null |
| user_id | uuid | FK → USER, not null |
| role | string | owner / coach / assistant, not null |
| created_at / updated_at | timestamptz | |

Índices: único `[organization_id, user_id]` (un usuario es miembro una sola vez) y `[user_id]`.

Reglas: una organización conserva siempre al menos un `owner` (no se puede degradar ni quitar al último, error 422). Quitar a un miembro **borra** su fila de membresía; la cuenta `USER` sigue intacta.

### INVITATION
Invitación para entrar en una organización como `coach` o `assistant` (NUTRI-043). El `token` es el secreto con el que se acepta. La fila se conserva después de aceptarla o revocarla, como histórico. Las invitaciones de **clientes** no usan esta tabla: viven en `COACH_CLIENT` (NUTRI-044).

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| organization_id | uuid | FK → ORGANIZATION, not null |
| invited_by_id | uuid | FK → USER, **nullable** desde NUTRI-075 (quien invita, un `owner`; nulo si invitó el staff en modo soporte, que queda en `SUPPORT_EVENT`) |
| email | string | not null, normalizado a minúsculas |
| role | string | coach / assistant, not null |
| token | string | not null, único (`has_secure_token`) |
| expires_at | timestamptz | not null, alta + 7 días |
| accepted_at | timestamptz | nulo mientras no se acepta |
| accepted_by_id | uuid | FK → USER, nulo mientras no se acepta |
| revoked_at | timestamptz | nulo salvo si el owner la revoca (o la sustituye una invitación nueva al mismo email) |
| created_at / updated_at | timestamptz | |

Índices: único `[token]`, `[organization_id, email]`, `[invited_by_id]`, `[accepted_by_id]`.

Estado (calculado, no es columna): `accepted` si `accepted_at`, `revoked` si `revoked_at`, `expired` si `expires_at` ya pasó, y si no `pending`. Solo hay **una pendiente por organización y email**: invitar de nuevo revoca la anterior. Aceptar exige que el email del usuario coincida (sin distinguir mayúsculas) y pasa su `USER.role` a `coach`.

### COACH_CLIENT
Vínculo entrenador ↔ cliente dentro de una organización (NUTRI-044). **La fila es también la invitación del cliente**: nace `invited` con un `code` y sin `client_id`; pasa a `active` cuando alguien acepta el código y a `archived` cuando se revoca la invitación, el entrenador archiva al cliente o el cliente se desvincula. Las filas archivadas se conservan como histórico. Quién ve y gestiona cada fila lo decide la matriz de permisos (`view_clients`, `invite_clients`, `assign_plans`, `reassign_clients`).

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| organization_id | uuid | FK → ORGANIZATION, not null |
| coach_id | uuid | FK → USER, not null. Miembro `owner` o `coach` de la organización. Si deja la organización, sus clientes siguen con él hasta que el owner los reasigna |
| client_id | uuid | FK → USER, nulo mientras `invited`; obligatorio en `active` |
| invited_by_id | uuid | FK → USER, **nullable**: si se borra la cuenta de quien invitó, el vínculo sigue y queda a nulo (`dependent: :nullify` en el modelo). También nulo si invitó el staff en modo soporte (NUTRI-075) |
| status | string | invited / active / archived, not null, default invited |
| email | string | nullable, normalizado a minúsculas. Con email, solo esa cuenta puede aceptar; sin email, cualquiera con el código |
| code | string | not null, único. 8 caracteres de `ABCDEFGHJKLMNPQRSTUVWXYZ23456789`; se acepta sin distinguir mayúsculas. Enlace `nutriforma://join/<code>` |
| expires_at | timestamptz | not null, alta + 7 días (cuenta solo mientras `invited`) |
| accepted_at | timestamptz | nulo hasta que se acepta |
| archived_at | timestamptz | nulo salvo en `archived` |
| engine_plans | boolean | not null, default false. Con `false`, el motor no genera planes para el cliente (409 en `/generate`, el job semanal lo salta). Con `true`, el calendario del entrenador es de solo lectura (`422 engine_plans_enabled`) y el motor no sobrescribe planes con `origin` ≠ `engine` (NUTRI-048) |
| created_at / updated_at | timestamptz | |

Índices: único `[code]`; **único parcial `[client_id] WHERE status = 'active'`** (`index_coach_clients_one_active_per_client`: un solo entrenador activo por cliente); `[client_id]`, `[coach_id]`, `[organization_id, coach_id]`, `[email]`, `[invited_by_id]`.

Reglas: una sola invitación abierta por organización y email (invitar de nuevo archiva la anterior); no se puede invitar el email de un miembro ni el de un cliente activo de la organización; aceptar falla (422) si la fila no está `invited`, ha caducado, es para otro email, el usuario es miembro de esa organización o ya tiene entrenador. Sobre una fila `archived` no se puede cambiar el entrenador ni `engine_plans`, ni añadir asistentes (422). Borrar la cuenta del entrenador o del cliente borra sus filas.

### COACH_CLIENT_ASSISTANT
Asistentes asignados a un cliente (NUTRI-044). Un `assistant` solo ve los clientes que tiene asignados.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| coach_client_id | uuid | FK → COACH_CLIENT, not null |
| assistant_id | uuid | FK → USER, not null. Miembro `assistant` de la organización |
| created_at / updated_at | timestamptz | |

Índices: único `[coach_client_id, assistant_id]` y `[assistant_id]`. Si el asistente sale de la organización, se borran sus asignaciones en ella.

### LIBRARY_FAVORITE
Favoritos de la biblioteca (NUTRI-045). Son **por usuario**, no por organización, y solo se marcan sobre elementos visibles en la biblioteca de la organización (`library_for`).

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| user_id | uuid | FK → USER, not null, `on_delete: cascade` |
| item_type | string | not null: `Exercise` / `Recipe` / `Food` |
| item_id | uuid | not null, sin FK (polimórfica). Al borrar el elemento se borran sus favoritos |
| created_at / updated_at | timestamptz | |

Índices: único `[user_id, item_type, item_id]` y `[item_type, item_id]`.

### BLOCK
Bloque reutilizable de una organización: una plantilla de sesión, semana o programa de entrenamiento (NUTRI-046) o de comida, día o semana de nutrición (NUTRI-047). **Una sola tabla para todos los tipos**: los bloques hoja guardan sus ítems (`BLOCK_EXERCISE` o `BLOCK_RECIPE`) y los compuestos referencian otros bloques (`BLOCK_SLOT`). Decisiones en `context/decisions/blocks-single-table-with-slots.md` y `context/decisions/nutrition-blocks-leaf-days-totals-on-read.md`. Permisos: las celdas `edit_library` / `publish_library` de la biblioteca (`LibraryItemPolicy`). API en `03-api/contrato-api.md` §12.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| organization_id | uuid | FK → ORGANIZATION, null (NUTRI-114). **Nulo = plantilla global de Nutriforma**: las organizaciones ven las `published` (`Block.library_for`), las duplican y las aplican, pero no las editan. Una organización con bloques no se puede borrar (`restrict_with_error`) |
| catalog_key | string | null, único (NUTRI-114). Clave de la plantilla en `backend/db/catalog/templates/*.yml`: obligatoria en un bloque global y prohibida en el de una organización (validado en el modelo) |
| kind | string | not null. Entrenamiento: `training_session` / `training_week` / `training_program` (NUTRI-046). Dieta: `meal` / `nutrition_day` / `nutrition_week` (NUTRI-047). **No se puede cambiar** después de crear |
| sport | string | `key` activa de `SPORT` (o null), opcional en cualquier tipo. Decide qué `metrics` admiten sus ejercicios |
| session_type | string | null; ⊆ `session_types` de su deporte (sin deporte, `Sport::SESSION_TYPES`). **Solo en los tipos de entrenamiento**: en un bloque de dieta es un error |
| name | string | not null, máx. 120. Búsqueda sin acentos (`unaccent`) |
| description | text | máx. 2000 |
| tags | string[] | not null, default `[]`; máx. 20, de hasta 40 caracteres, sin repetir |
| status | string | draft / published, not null, default draft |
| source | string | manual / plan / ai, not null, default manual. `plan` = guardado desde una sesión o un día de dieta de un cliente; `ai` = generado con IA (NUTRI-056, siempre en borrador al nacer) |
| created_by_id | uuid | FK → USER, null, `on_delete: nullify`. Decide quién puede publicarlo o borrarlo |
| copied_from_id | uuid | null, **sin FK**: el original de un duplicado puede borrarse |
| source_session_id | uuid | null, **sin FK**: la sesión del plan de origen puede borrarse o regenerarse |
| version | integer | not null, default 1. Sube en 1 con cada edición; la API lo usa como bloqueo optimista opcional (409) |
| target | jsonb | null (NUTRI-052). Objetivo nutricional de una comida, un día o una semana de nutrición: `{ "kcal": 2400, "protein": 150.0, "carbs": 250.0, "fat": 70.0 }`, cada clave opcional (kcal entero de 100 a 10 000; gramos de 0 a 1 000 con un decimal). En una semana es por día. Solo en los tipos de dieta (en uno de entrenamiento es un error); se normaliza y valida en el modelo (`Nutrition::BlockTarget`). Escalar el bloque fija `kcal` al objetivo y escala los macros |
| allow_substitutions | boolean | not null, default true (NUTRI-054). Se usa en los tipos hoja (`training_session`, `meal`, `nutrition_day`) y se copia a `SESSION` / `MEAL` al aplicar, copiar, reaplicar, duplicar y guardar como bloque |
| created_at / updated_at | timestamptz | |

Índices: `[organization_id, kind]`, GIN `[tags]`, `[created_by_id]`, único `[catalog_key]`.

**Plantillas globales (NUTRI-114, contenido PROVISIONAL hasta que lo valide el socio experto).** Los ficheros `backend/db/catalog/templates/*.yml` son la fuente de la verdad y `catalog:templates` (incluida en `catalog:seed`, `Catalog::TemplateLoader`) es lo único que escribe bloques globales: crea las que faltan, no toca las que no han cambiado, actualiza en sitio las que sí (`version + 1`) y nunca borra; una plantilla se retira con `status: draft`. Todo o nada: un error aborta la carga con el fichero y la clave. Un bloque global solo se compone de bloques globales. Duplicarlo copia el árbol entero en la organización (`Blocks::DuplicateBlock`). Deshacer la migración vuelve a poner `organization_id` not null, así que falla (sin perder datos) mientras haya bloques globales.

Reglas: una sesión tiene ejercicios y nunca huecos; una comida o un día de nutrición tienen recetas y nunca huecos ni ejercicios; una semana, un programa o una semana de nutrición tienen huecos y nunca ejercicios ni recetas (se valida en los modelos y en `Blocks::SaveBlock`, no con restricciones de la BD). Un bloque que es hijo de otro no se puede borrar (422); al borrarlo se borran sus ejercicios, sus recetas y sus huecos.

Los totales de kcal y macros de los bloques de dieta **no se guardan**: se calculan al leer (`Blocks::NutritionQuery` + `Nutrition::BlockTotals`) desde los macros por ración de cada `RECIPE`, que pueden cambiar después de guardar el bloque. Las etiquetas de dieta y los alérgenos del bloque también se derivan de sus recetas al leer.

### BLOCK_EXERCISE
Ejercicio pautado dentro de un bloque `training_session` (NUTRI-046).

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| block_id | uuid | FK → BLOCK, not null, `on_delete: cascade`. Debe ser una sesión |
| exercise_id | uuid | FK → EXERCISE, not null, **restrict**: un ejercicio usado en un bloque no se puede borrar (422 `in_use`). Debe estar en la biblioteca de la organización (`library_for`) |
| position | integer | not null, default 0. Orden en la sesión, renumerado 0..n-1 al guardar |
| sets | integer | ≥ 0, opcional |
| reps | string | "8-10", "30s"…, máx. 30 |
| duration_seconds | integer | ≥ 0, opcional |
| distance_m | integer | ≥ 0, opcional |
| intensity | string | máx. 60 ("70 % 1RM", "suave") |
| rest_seconds | integer | ≥ 0, opcional |
| rounds | integer | ≥ 0, opcional |
| notes | text | máx. 1000 |
| metrics | jsonb | not null, default `{}`. Métricas propias del deporte (`{ "rpe": 8 }`): claves ⊆ `metrics` del deporte del bloque (sin deporte, `Sport::METRICS`); valores numéricos ≥ 0, salvo `pace` y `heart_rate_zone`, que admiten texto corto (máx. 20) |
| created_at / updated_at | timestamptz | |

Índices: `[block_id]`, `[exercise_id]`.

Las columnas de pauta valen para cualquier deporte; `metrics` es lo específico. Si cambia el deporte del bloque, se revalidan las métricas de sus ejercicios.

### BLOCK_RECIPE
Receta de un bloque de dieta `meal` o `nutrition_day` (NUTRI-047). Las comidas de un día salen de agrupar sus filas por `meal_type`: un día no se compone de bloques `meal` (decisión en `context/decisions/nutrition-blocks-leaf-days-totals-on-read.md`).

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| block_id | uuid | FK → BLOCK, not null, `on_delete: cascade`. Debe ser una comida o un día de nutrición (una semana de nutrición se compone de días, no de recetas) |
| recipe_id | uuid | FK → RECIPE, not null, **restrict**: una receta usada en un bloque no se puede borrar (422 `in_use`). Debe estar en la biblioteca de la organización (`library_for`: global publicada o propia) |
| position | integer | not null, default 0. Orden en el bloque, renumerado 0..n-1 al guardar |
| servings | float | not null, default 1.0. > 0 y ≤ 50. Multiplica los macros por ración de la receta; al escalar se redondea a 0,01 |
| meal_type | string | null; ∈ `MEAL.type` (breakfast / lunch / dinner / snack). **Obligatorio en un día de nutrición**, opcional en una comida |
| time | string | null; hora `HH:MM` (00:00–23:59), como `PROFILE.meal_times` |
| notes | text | máx. 1000 |
| created_at / updated_at | timestamptz | |

Índices: `[block_id, position]`, `[recipe_id]`.

Sin columnas de totales: los kcal y macros de cada fila (receta × `servings`), de cada comida y del bloque se calculan al leer.

### BLOCK_SLOT
Hueco de un bloque compuesto (NUTRI-046; semana de nutrición, NUTRI-047): coloca un bloque hijo en un día relativo al inicio del padre. Composición **por referencia**: el hijo no se copia, así que editarlo cambia todos los bloques que lo usan.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| parent_block_id | uuid | FK → BLOCK, not null, `on_delete: cascade` |
| child_block_id | uuid | FK → BLOCK, not null, **restrict**: un bloque en uso no se puede borrar |
| day_offset | integer | not null, default 0. Semana y semana de nutrición: 0–6. Programa: ≥ 0 y múltiplo de 7 |
| position | integer | not null, default 0. Orden dentro del mismo día, renumerado 0..n-1 al guardar |
| created_at / updated_at | timestamptz | |

Índices: `[parent_block_id, day_offset, position]` y `[child_block_id]`.

Reglas: una semana solo contiene sesiones; un programa, semanas o programas; una semana de nutrición, solo días de nutrición y **como mucho uno por `day_offset`** (el mismo día guardado sí puede repetirse en varios días; se valida en el modelo, sin índice único). El hijo es de la misma organización y nunca el propio padre ni uno de sus antecesores (sin ciclos); el árbol, contando los bloques que ya contienen al padre, tiene como mucho 4 niveles. Los ciclos y la profundidad los comprueba `Blocks::SaveBlock` (necesitan el árbol entero); el PORO `Blocks::Schedule` expande el árbol en sesiones por día.

### CALENDAR_OPERATION
Registro de las operaciones que un entrenador hace sobre el calendario de un cliente (NUTRI-048): aplicar un bloque, copiar un rango, mover una sesión o comida, reaplicar o escribir un borrador del motor. Sirve para **deshacer** (una pila: la última no deshecha del cliente) y para **reaplicar**. Las ediciones puntuales de una sesión o comida no son operaciones. Decisión en `context/decisions/calendar-operations-log-with-snapshot-undo.md`. API en `03-api/contrato-api.md` §13.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| organization_id | uuid | FK → ORGANIZATION, not null (restrict). Se borra con la organización |
| client_id | uuid | FK → USER, not null. El cliente; se borra con su cuenta |
| performed_by_id | uuid | FK → USER, null, `on_delete: nullify`. El entrenador que la hizo |
| kind | string | not null. `apply` / `copy` / `move` / `reapply` / `engine_draft` / `adjustment` |
| block_id | uuid | FK → BLOCK, null, `on_delete: nullify`. El bloque aplicado (`apply`, `reapply`) |
| reapplied_from_id | uuid | FK → CALENDAR_OPERATION, null, `on_delete: nullify`. La operación que repite un `reapply` |
| mode | string | null; `replace` / `append` (`move` no lo usa) |
| starts_on / ends_on | date | rango de fechas afectado |
| payload | jsonb | not null, default `{}`. Ver abajo |
| undone_at | timestamptz | null; cuándo se deshizo |
| created_at / updated_at | timestamptz | |

Índices: `[client_id, created_at]`, `[organization_id]`, `[performed_by_id]`, `[block_id]`, `[reapplied_from_id]`.

Formato de `payload` (lo escribe `Calendar::Writer`):

```json
{
  "created": { "training_plans": ["uuid"], "nutrition_plans": ["uuid"],
               "sessions": ["uuid"], "meals": ["uuid"] },
  "removed": { "sessions": [ { "id": "uuid", "training_plan_id": "uuid", "day": 3, "...": "todas las columnas",
                               "session_exercises": [ { "id": "uuid", "...": "todas las columnas" } ] } ],
               "meals": [ { "id": "uuid", "nutrition_plan_id": "uuid", "...": "todas las columnas" } ] },
  "moved":   [ { "type": "session", "id": "uuid", "from_plan_id": "uuid", "from_day": 2, "from_position": 0 } ],
  "options": { "starts_on": "2027-01-04", "until": null, "weekdays": null, "mode": "replace", "meal_type": null }
}
```

- `created`: ids de lo que escribió la operación, planes incluidos.
- `removed`: **copia completa** de las filas que quitó (modo `replace`), con sus ejercicios. Deshacer las restaura **con sus ids y fechas originales**; una fila cuyo plan o receta ya no existe no se restaura (se informa).
- `moved`: dónde estaba cada fila que cambió de plan, día o posición (solo `move`).
- `updated` (solo `adjustment`, NUTRI-061): valores anteriores de lo que cambió, `{ "meals": [{ "id", "servings" }], "nutrition_plans": [{ "id", "target_kcal", "protein", "carbs", "fat" }], "session_exercises": [{ "id", "sets" }], "sessions": [{ "id", "duration_minutes" }] }`. Deshacer los repone (no en lo completado).
- `options`: lo que se pidió (fechas, días de la semana, modo, tipo de comida, alcance…), para que un `reapply` lo repita.
- El tamaño está acotado: un `apply` cubre como mucho 364 días; un `copy`, 28 días × 12 destinos.

Reglas: una fila que el cliente ya **completó** (`COMPLETION`) nunca se borra, ni al reemplazar ni al deshacer. Deshacer borra lo creado, restaura lo quitado, devuelve lo movido y borra los planes creados que quedan vacíos; después marca `undone_at`. Las operaciones de un cliente se serializan con un bloqueo de fila sobre su `COACH_CLIENT`.

### ADMIN
Cuenta de staff interno (superadmin/operador). Separada de `USER` (usuarios finales de la app). Da acceso al panel de administración web (ver §Administración).

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| email | string | único |
| name | string | |
| role | string | superadmin / operator. Los entrenadores **no** son `ADMIN`: son `USER` con `role: coach` y membresías (NUTRI-043) |
| created_at | timestamptz | |

### SUPPORT_EVENT
Auditoría del **modo soporte** (NUTRI-075): el staff abre el panel de una organización con los permisos de su `owner`, sin membresía ni `USER` falso. Cada entrada, salida y escritura deja una fila. Lo que el staff crea queda **sin autor** (`created_by_id`/`invited_by_id` nulos) y esta tabla guarda quién fue. Las filas no se editan.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| admin_id | uuid | FK → ADMIN, not null (restrict: la auditoría conserva quién lo hizo) |
| organization_id | uuid | FK → ORGANIZATION, not null, `on_delete: cascade` |
| action | string | not null, check: enter / exit / create / update / destroy |
| resource_type | string | nullable, modelo tocado (`Block`, `Exercise`, `CoachClient`…) |
| resource_id | uuid | nullable, id del registro (el nuevo, en una creación o copia) |
| detail | string | nullable, acción del panel (`blocks#duplicate`) |
| created_at | timestamptz | not null (sin `updated_at`) |

Índices: `[organization_id, created_at]` y `[admin_id]`.

### PLAN_EXPORT
PDF del plan de un cliente pedido desde el panel del entrenador (NUTRI-039, tabla `plan_exports`). Hasta 7 días se genera en la misma petición; más largo, `PlanExportJob` y aviso `plan_export_ready`. El fichero va en Active Storage (`file`) y se sirve desde el controlador tras comprobar la política, nunca con URL firmada. `PlanExportSweepJob` (cada día a las 04:00, Europe/Madrid) borra las caducadas con su fichero y marca como `failed` (`timed_out`) las que llevan más de 1 h sin terminar.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| coach_client_id | uuid | FK → COACH_CLIENT, not null, `on_delete: cascade` |
| requested_by_id | uuid | FK → USER, nullable, `on_delete: nullify`. Nulo si lo pidió el staff en modo soporte |
| starts_on / ends_on | date | not null, check `ends_on >= starts_on`; máx. 92 días (validado en `PlanPdf::Request`) |
| content | string | not null, default `all`, check: `all` / `training` / `nutrition` |
| status | string | not null, default `queued`, check: `queued` / `running` / `succeeded` / `failed` |
| error_code | string | nullable: `render_failed` / `timed_out` / `nothing_planned` / `client_not_active` |
| finished_at | timestamptz | nullable |
| expires_at | timestamptz | not null; creación + 7 días. «Caducada» se deriva de esta fecha, no es un estado |
| created_at / updated_at | timestamptz | |

Índices: `[coach_client_id, created_at]`, `[expires_at]`, `[requested_by_id]`.

### AI_GENERATION
Una generación con IA (NUTRI-055 ítems de biblioteca, NUTRI-056 bloques): un encargo (`Ai::Brief`) que `Ai::RunGeneration` convierte en `count` ejercicios o recetas **borrador**, o en **un bloque** (con todo su árbol) también como borrador. `organization_id` nulo = generación del staff de contenido global. Ver `11-plataforma-entrenador/vision.md` §IA.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| organization_id | uuid | FK → ORGANIZATION, nullable (null = staff/global), `on_delete: cascade` |
| user_id | uuid | FK → USER, nullable, `on_delete: nullify`. El entrenador que lo pidió (recibe el aviso `generation_done`) |
| admin_id | uuid | FK → ADMIN, nullable, `on_delete: nullify`. El staff que lo pidió (contenido global o modo soporte) |
| kind | string | not null, check: `exercise`, `recipe` y, desde NUTRI-056, los bloques `training_session`, `training_week`, `training_program`, `nutrition_day`, `nutrition_week` (`AiGeneration::BLOCK_KINDS`; exigen organización: no hay bloques globales) |
| count | integer | not null, default 5, check 1–10 (siempre 1 en los bloques) |
| brief | jsonb | not null, default `{}`. Encargo validado: sport, level, equipment (home/gym), goal (≤ 200), diet, excluded_allergens, meal_type, notes (≤ 500). Con bloques añade weeks (2–16), days_per_week (1–7), session_minutes (15–240), injury_areas, kcal, meals_per_day (2–6) y client_id; los datos del cliente (lesiones, alergias, dieta, kcal) se mezclan en el encargo guardado, nunca su nombre o email |
| status | string | not null, default `queued`, check: queued / running / succeeded / partial / failed |
| model | string | modelo de Claude usado (`AI_MODEL`, por defecto `claude-haiku-5-5`; los bloques usan `AI_BLOCK_MODEL`, por defecto `claude-sonnet-5-5`, provisional) |
| item_ids | uuid[] | not null, default `[]`. Borradores creados (`EXERCISE` o `RECIPE`). En los bloques son solo los elementos **nuevos** de biblioteca que la IA tuvo que crear porque faltaban (máx. 5): ejercicios en los de entreno, recetas en los de dieta. Los bloques generados van en `block_id` |
| block_id | uuid | FK → BLOCK, nullable, `on_delete: nullify` (NUTRI-056). El bloque raíz guardado (programa, semana, sesión, día…); si se elimina, la generación se conserva |
| warnings | jsonb | not null, default `[]` (NUTRI-056). Reglas blandas incumplidas, `[{ code, params }]` (`volume_jump`, `sets_above_level`, `days_per_week_mismatch`, `kcal_off_target`); el bloque se guarda igualmente y la tarjeta los muestra en «Revisar» |
| rejected | jsonb | not null, default `[]`. `[{ index, name, reasons[] }]`, motivos en `ai.rejection_reasons` |
| error_code | string | nullable: quota_exceeded / refused / invalid_output / client_error / timed_out (sin terminar a los 30 min: `AiGenerationSweepJob`, cada 10 min) |
| started_at / finished_at | timestamptz | nullable |
| created_at / updated_at | timestamptz | |

Índices: `[organization_id, created_at]`, `[user_id]`, `[admin_id]`, `[block_id]`.

> **Bloques con IA (NUTRI-056):** el árbol entero (sesiones, días, semanas y raíz) se guarda en una transacción con `BLOCK.source = "ai"` y `status = draft`; `created_by` es quien lo pidió. Mientras sea `draft` el editor enseña la etiqueta «IA» y el aviso de revisión.

### AI_USAGE
Tokens y coste estimado de cada llamada a la IA (NUTRI-055); base de la cuota mensual por organización (`Ai::Quota`: suma de entrada + salida del mes natural). Las filas no se editan.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| organization_id | uuid | FK → ORGANIZATION, nullable (null = staff, sin cuota), `on_delete: cascade` |
| ai_generation_id | uuid | FK → AI_GENERATION, nullable, `on_delete: nullify` (el coste se conserva) |
| image_generation_id | uuid | FK → IMAGE_GENERATION, nullable, `on_delete: nullify` (NUTRI-058: el gasto de una imagen; con ella `model` es `proveedor/modelo` y los tokens 0, así que no cuenta para la cuota de tokens) |
| model | string | not null |
| input_tokens / output_tokens | integer | not null, default 0 |
| cost_usd | decimal(10,6) | not null, default 0. Según la tabla de precios de `config/ai.yml` (provisional); modelo sin precio → 0 |
| created_at | timestamptz | not null (sin `updated_at`) |

Índices: `[organization_id, created_at]`, `[ai_generation_id]`, `[image_generation_id]`.

### IMAGE_STYLE
Estilo de imagen con IA (NUTRI-057): proveedor, modelo, prompts, encuadre, referencias, LoRA/URL de estilo y semilla, para que las imágenes de IA (NUTRI-058) compartan identidad visual. `organization_id` nulo = estilo global del staff. **Como mucho uno `active` por ámbito (organización o global) y `item_kind`** (provisional): al guardar uno como activo, `Images::SaveStyle` desactiva el anterior en la misma transacción. `ImageStyle.effective_for(organization, item_kind)` devuelve el activo de la organización, si no el global activo, si no nada.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| organization_id | uuid | FK → ORGANIZATION, nullable (null = global/staff), `on_delete: cascade` |
| created_by_id | uuid | FK → USER, nullable, `on_delete: nullify` |
| name | string(80) | not null, 1–80 |
| item_kind | string | not null, check: `recipe`, `exercise` |
| provider | string | not null, default `fal`: `fal` / `openai` / `fake` (`config/images.yml`) |
| model | string | not null; debe estar en la lista del proveedor (`Images::Config.models_for`) |
| base_prompt | text | not null, ≤ 2000 |
| negative_prompt | text | nullable, ≤ 1000 |
| aspect_ratio | string | not null, default `16:9`, check: `16:9`, `4:3`, `1:1`, `3:4`, `9:16` |
| style_url | string(500) | nullable, https. Pesos LoRA (solo `fal-ai/flux-lora`) o referencia de estilo |
| seed | integer | nullable, 0–2147483647 |
| active | boolean | not null, default false |
| created_at / updated_at | timestamptz | |

Adjuntos (Active Storage): `reference_images` (PNG/JPEG/WebP, ≤ 5 MB cada una, máx. 4; se guardan, aún no se envían al proveedor, provisional).

Índices: `[organization_id]`, `[created_by_id]`, únicos parciales `[organization_id, item_kind] WHERE active AND organization_id IS NOT NULL` y `[item_kind] WHERE active AND organization_id IS NULL`.

### IMAGE_GENERATION
Una generación de imagen de un estilo. Sirve a dos usos (`purpose`): la **vista previa** de un estilo sobre un elemento de muestra (NUTRI-057: `Images::StartPreview` → `ImagePreviewJob` → `Images::RunPreview`) y la **imagen de un elemento** de la biblioteca (NUTRI-058: `Images::StartItem` / `StartBatch` → `ImageItemJob` → `Images::RunGeneration`), cuyo `sample` es el elemento al que irá la imagen. `provider` y `model` son los **realmente usados** (el proveedor de prueba `fake` si falta la clave). Una generación `item` terminada queda como **borrador** (`review_status: pending`) y no toca el elemento hasta que `Images::Approve` la aprueba.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| image_style_id | uuid | FK → IMAGE_STYLE, not null, `on_delete: cascade` |
| organization_id | uuid | FK → ORGANIZATION, nullable (null = staff/global), `on_delete: cascade` |
| user_id | uuid | FK → USER, nullable, `on_delete: nullify` (el entrenador que la lanzó) |
| admin_id | uuid | FK → ADMIN, nullable, `on_delete: nullify` (staff: estilo global o modo soporte) |
| sample_type / sample_id | string / uuid | not null, polimórfica sin FK: `Recipe` / `Exercise`. Si se borra, la ejecución falla con `sample_missing` |
| provider / model | string | not null, los realmente usados |
| prompt | text | not null. Prompt base + «Subject:» (solo texto de catálogo, nunca datos personales) + encuadre (`Images::PromptBuilder`) |
| negative_prompt | text | nullable |
| aspect_ratio | string | not null |
| seed | integer | nullable. La del estilo o una aleatoria; null si el proveedor la ignora (OpenAI) |
| status | string | not null, default `queued`, check: queued / running / succeeded / failed |
| error_code | string | nullable: provider_error / sample_missing / timed_out (sin terminar a los 30 min: `AiGenerationSweepJob`) |
| estimated_cost_usd | decimal(10,4) | not null, default 0. Precio por imagen de `config/images.yml` (provisional) |
| started_at / finished_at | timestamptz | nullable |
| purpose | string | not null, default `preview`, check: preview / item (NUTRI-058) |
| batch_id | uuid | nullable. Agrupa las generaciones de una acción por lotes (sin tabla propia) |
| review_status | string | nullable, check: pending / approved / discarded. Null en las vistas previas; las `item` terminadas pasan a `pending` |
| variation_note | string(200) | nullable. Nota del entrenador que se añade al prompt al generar o regenerar con una variación |
| attempts | integer | not null, default 0. Reintentos por fallo transitorio del proveedor (2 más, 30 s entre ellos; luego `failed`) |
| reviewed_at | timestamptz | nullable. Cuándo se aprobó o descartó |
| created_at / updated_at | timestamptz | |

Adjuntos (Active Storage): `image` (la imagen generada). Índices: `[image_style_id, created_at]`, `[organization_id, created_at]`, `[sample_type, sample_id]`, `[sample_type, sample_id, review_status]`, `[batch_id]`, `[user_id]`, `[admin_id]`.

> **Imágenes de elementos (NUTRI-058):** al **aprobar** un borrador, `Images::Approve` guarda en el `RECIPE`/`EXERCISE` la URL absoluta y permanente del fichero (`image_url`, `rails_blob_url`), `image_origin = "ai"` e `image_credit`, marca la generación `approved` y descarta los otros borradores pendientes de ese elemento. La imagen anterior no se borra: queda su generación y su fichero. Por eso un `IMAGE_STYLE` con imágenes de elementos (no fallidas) **no se puede eliminar**, solo desactivar. Cada generación terminada escribe además una fila en `AI_USAGE` (coste en USD, 0 tokens).

> **Active Storage (NUTRI-057):** tablas `active_storage_blobs`, `active_storage_attachments` y `active_storage_variant_records` con ids uuid (también `record_id`). Disco en desarrollo y test; en producción disco local sobre un volumen de Kamal hasta tener un bucket S3 (provisional). Sin análisis ni variantes (no hay gema de imagen).

### MANUAL_ENTRY
Página del manual interno del equipo (NUTRI-040, tabla `manual_entries`), en Markdown y en español. La siembra `manual:seed` (incluida en `db:seed`) desde `backend/db/manual/<key>.md` crea **solo las claves que faltan**: lo editado en el panel no se pisa y una entrada sembrada que se borre vuelve a crearse en la siguiente siembra.

| Campo | Tipo | Notas |
|---|---|---|
| id | uuid | PK |
| key | string | nullable, única. Nombre del fichero de la semilla; las entradas creadas en el panel no tienen |
| title | string | not null |
| category | string | not null: `training` / `nutrition` / `tracking` / `catalog` / `ai` / `accounts` / `coaching` / `operations` (lista cerrada, nombres por i18n) |
| position | integer | not null, default 0 (0–9999). Orden dentro de la categoría |
| body | text | not null, Markdown; el HTML se filtra al mostrarlo |
| created_at / updated_at | timestamptz | |

Índices: único `[key]` y `[category, position]`.

## Administración

El backend necesita un **panel de administración web interno desde el MVP 1** —no confundir con el "panel de entrenador" del MVP 4—. El contrato de API establece que los catálogos no tienen CRUD público; alguien tiene que poblarlos. Funciones mínimas del admin en MVP 1:

- **Catálogos:** crear/editar `RECIPE` (+ sus `RECIPE_FOOD`), `FOOD`, `EXERCISE`. Desde MVP 3, **revisar y aprobar** el contenido en estado `draft` generado por IA (`ai_origin`) antes de publicarlo.
- **Suscripciones:** ver/cambiar `USER.subscription`, gestionar altas/bajas, incidencias de pago (Stripe).
- **Soporte:** consultar perfil, planes, check-ins y `SUBSTITUTION` de un usuario para dar soporte.
- **Superadmin:** gestión de cuentas `ADMIN`.
- **Manuales** (NUTRI-040): `/admin/manual`, índice por categoría y ficha de cada `MANUAL_ENTRY`. Cualquier `ADMIN` lee, crea y edita; solo `superadmin` borra (provisional). Los entrenadores no lo ven.
- **Organizaciones** (NUTRI-043): listado en `/admin/organizations` con búsqueda por nombre, número de miembros, email del primer owner y fecha de alta; ficha `/admin/organizations/{id}` con los miembros (nombre con enlace a su ficha de usuario, email y rol) y las invitaciones pendientes (email, rol, quién invitó y caducidad; **nunca el token**). La ficha de usuario muestra su tipo de cuenta (`USER.role`) y una tarjeta con sus organizaciones y su rol en cada una.
- **Modo soporte** (NUTRI-075): desde el listado o la ficha, «Abrir panel» (`POST /admin/organizations/{id}/support`) abre el panel del entrenador de esa organización (`/admin/panel`) con los permisos de su `owner` (provisional), sin membresía ni `USER` falso; «Salir» (`DELETE /admin/panel/support`) vuelve a la ficha. Cada entrada, salida y escritura queda en `SUPPORT_EVENT` y la ficha enseña las 20 últimas. Lo que crea el staff queda sin autor (solo un `owner` lo publica o lo borra).

Implementación (Rails): un panel propio `Backoffice::` en ERB + Tailwind sobre los modelos, protegido por autenticación de `ADMIN` (se evaluaron ActiveAdmin / Avo / Administrate y se descartaron: el panel es pequeño y el sistema visual es propio). Es CRUD web casi gratuito en Rails. El **panel de entrenador del MVP 4** se construye sobre estas mismas tablas con `USER.role`, `ORGANIZATION` y `MEMBERSHIP` (NUTRI-043), no ampliando `ADMIN`. Vive en el mismo `/admin` (`/admin/panel/…`, NUTRI-073): la página de acceso acepta `ADMIN` y `USER` con membresía, y cada uno ve su menú.

## Notas para fases siguientes

- MVP 2 (Hyrox, CrossFit): los deportes ya existen en `SPORT` (NUTRI-049); MVP 2 añade su metodología al motor y marca `engine_supported`.
- MVP 3 (IA): el histórico de `CHECKIN`, `ADJUSTMENT`, `SUBSTITUTION` y `COMPLETION` alimenta el motor de aprendizaje (la sustitución es señal de preferencia; el cumplimiento, de adherencia).
- MVP 4 (panel de entrenador): organizaciones, membresías e invitaciones de miembros (NUTRI-043), el vínculo entrenador↔cliente con sus invitaciones (`COACH_CLIENT`, NUTRI-044), la biblioteca privada por organización con favoritos (NUTRI-045), los bloques de entrenamiento (`BLOCK`, NUTRI-046), los de dieta (`BLOCK_RECIPE`, NUTRI-047) y el calendario del cliente con su registro de operaciones (`CALENDAR_OPERATION`, NUTRI-048) ya existen (ver `11-plataforma-entrenador/vision.md`).
