# Contrato de API — MVP 1

Endpoints que conectan la app (frontend) con el servidor (backend). **Stack cerrado:** API REST en **Rails 8 (modo API)** — ver `04-stack/stack-tecnologico.md`. Incorpora las decisiones de `07-decisiones/decisiones-modelado.md` y las señales de microbiota de `06-microbiota/`.

> **Admin:** existe además un **panel de administración web interno** (catálogos, suscripciones, soporte) que no forma parte de esta API pública de la app; se implementa con una solución de admin de Rails sobre los modelos. Ver §Administración en `02-datos/esquema-bd.md`.

## Convenciones

- **Formato:** JSON en peticiones y respuestas.
- **Autenticación:** token JWT en la cabecera `Authorization: Bearer <token>` en todos los endpoints salvo registro, login, recuperación de contraseña (`/auth/password`, NUTRI-033) y las vistas previas de invitaciones (`GET /invitations/{token}` y `GET /client-invitations/{code}`).
- **Base URL (ejemplo):** `https://api.nutriforma.app/v1`
- **IDs:** `uuid`.
- **Errores:** código HTTP estándar + cuerpo `{ "error": "mensaje" }`.
  - `400` datos inválidos · `401` sin autenticar · `403` sin permiso · `404` no encontrado · `409` conflicto · `422` regla de negocio o validación · `429` demasiadas peticiones · `500` error de servidor.
  - Todos los mensajes salen de i18n (locale `es`). El `404` es siempre genérico (`"No encontrado"`): no revela el modelo ni el id buscado (NUTRI-043).
- **Zona horaria (NUTRI-023):** cabecera opcional `X-Time-Zone: <IANA>` (p. ej.
  `Europe/Madrid`) en cualquier petición autenticada. Define "hoy" para el
  calendario de los planes (`today_day`, `period`) y el `starts_on` de un plan
  generado. Ausente o desconocida (`Foo/Bar`) → zona de la app (`Madrid`), nunca
  un error. Los jobs encolados desde una petición (regeneración tras check-in o
  cambio de perfil) heredan su zona; los demás usan la de la app.
- **Fechas:** `"YYYY-MM-DD"` (ISO 8601).

---

## 1. Autenticación y usuario

El token JWT viaja en la cabecera `Authorization` de la respuesta de registro
y login, no en el body.

**Usuario (JSON común a `/auth/*` y `/users/me`).** `role` y `memberships`
llegan con NUTRI-043 (plataforma del entrenador); `coach`, con NUTRI-044:
```
{ "id", "email", "name",
  "role": "athlete" | "coach",
  "subscription": "free" | "pro" | "elite",
  "memberships": [ { "id", "organization_id", "organization_name",
                     "role": "owner" | "coach" | "assistant" } ],
  "coach": { "id", "coach_name", "organization_name",
             "engine_plans": false, "since" } | null,
  "consented_at": ISO8601 | null,
  "disclaimer_version": int | null,
  "disclaimer_accepted_at": ISO8601 | null,
  "created_at" }
```
`role` es el tipo de cuenta: `athlete` (deportista, por defecto) o `coach`
(cuenta profesional). Los roles dentro de un negocio viven en `memberships`
(ver §9). Un deportista tiene `memberships: []`. La app del deportista solo
lee `role`, para llevar una cuenta de entrenador al aviso del panel web
(NUTRI-074).

`coach` es el entrenador activo del usuario **como cliente** (§10), o `null`.
`id` es el del vínculo (`coach_clients`), no el del entrenador; `since` es la
fecha en que aceptó la invitación. Es el mismo objeto que `GET /coach`.

### POST /auth/register
Crea una cuenta. Público.
```
Body:    { "user": { "email": "...", "password": "...", "name": "...",
                     "role": "athlete" | "coach",          (opcional, por defecto athlete)
                     "organization_name": "...",           (opcional, solo con role coach)
                     "invitation_token": "...",            (opcional)
                     "invitation_code": "K7PX9QAM",        (opcional, NUTRI-044)
                     "consent": true,                      (obligatorio, NUTRI-034)
                     "disclaimer_version": 1,              (opcional, NUTRI-034)
                     "disclaimer_accepted_at": "ISO8601" } } (opcional, NUTRI-034)
201:     { "user": { ...usuario } }        + cabecera Authorization: Bearer <token>
422:     sin `consent: true` ("Debes aceptar la política de privacidad para crear
         la cuenta"; no se crea nada),
         email repetido o inválido, contraseña corta, role distinto de athlete|coach,
         invitation_token desconocido, o invitación no aceptable (ver §9.3),
         invitation_code desconocido ("El código de invitación no es válido")
         o no aceptable (ver §10)
```
- `consent: true` (NUTRI-034) es obligatorio y fija `consented_at`. La
  aceptación del aviso médico (`disclaimer_version` + `disclaimer_accepted_at`)
  que la app guardó antes de registrarse se envía aquí para no perderla.
- `role: "coach"` crea, en la misma transacción, una **organización** con el
  usuario como `owner`. Nombre: `organization_name` o, si falta,
  «Organización de <nombre o email>».
- `invitation_token`: el usuario se registra y **acepta la invitación** (mismas
  reglas que `POST /invitations/{token}/accept`). Queda como cuenta `coach`.
- `invitation_code` (NUTRI-044): el usuario se registra como deportista y
  **acepta la invitación de cliente** (mismas reglas que
  `POST /client-invitations/{code}/accept`). La respuesta ya trae `coach`.
- Si algo falla (rol inválido, invitación caducada, email que no coincide…) no
  se crea nada: ni usuario, ni organización, ni membresía, ni vínculo.

### DELETE /auth/register
Borra la cuenta autenticada (Devise). Se rechaza mientras el usuario sea el
**último owner** de alguna organización (NUTRI-043): la organización debe
conservar siempre un propietario. La app usa `DELETE /users/me`, que hace el
borrado completo RGPD (NUTRI-034).
```
204:     cuenta borrada (con sus membresías)
422:     "La organización debe tener al menos un propietario"
```

### POST /auth/login
Inicia sesión. Público.
```
Body:    { "user": { "email": "...", "password": "..." } }
200:     { "user": { ...usuario } }        + cabecera Authorization: Bearer <token>
401:     credenciales incorrectas
```

### POST /auth/password (NUTRI-033)
Pide el email para crear una contraseña nueva. Público. Vale para cualquier
cuenta de usuario, deportista o entrenador (el staff usa `/admin/password`).
```
Body:    { "user": { "email": "..." } }
202:     { "message": "Si el email tiene una cuenta, en unos minutos recibirás
                       un enlace para crear una contraseña nueva." }
429:     más de 10 peticiones por hora desde la misma IP (límite provisional)
```
- La respuesta es **siempre la misma**: con un email con cuenta, sin cuenta,
  vacío o mal escrito, e incluso sin el objeto `user`. No revela si existe la
  cuenta.
- El email se envía en segundo plano, con un enlace a la app:
  `<APP_WEB_URL>/reset-password?token=<token>` (en la app nativa,
  `nutriforma://reset-password?token=<token>`). Caduca a las 6 horas y sirve
  una sola vez. Pedir otro anula el anterior.
- No se envía otro email si el último a esa cuenta tiene menos de 1 minuto; la
  respuesta no cambia.

### PUT /auth/password (NUTRI-033)
Guarda la contraseña nueva con el token del enlace. Público.
```
Body:    { "user": { "reset_password_token": "...", "password": "..." } }
204:     contraseña cambiada, sin body ni token JWT: el usuario inicia sesión después
422:     token ausente, desconocido, ya usado o caducado
         ("El enlace no es válido o ha caducado. Pide uno nuevo.", el mismo
         mensaje para todos);
         contraseña vacía, de menos de 6 o de más de 128 caracteres (su mensaje
         de validación; el token sigue sirviendo)
```
Al cambiarla se cierran todas las sesiones: los JWT ya emitidos dejan de valer
(`401`) y también la sesión web del panel del entrenador.

### GET /users/me
Devuelve el usuario autenticado.
```
200:     { ...usuario }
```

### PUT /users/me/disclaimer (NUTRI-034)
Guarda la aceptación del aviso médico (la que la app guarda en local, NUTRI-035).
```
Body:    { "version": 1, "accepted_at": "2026-12-18T10:00:00Z" }
200:     { ...usuario }
422:     versión no entera positiva o fecha no ISO8601
         ("La versión o la fecha de aceptación del aviso no son válidas")
```

### GET /users/me/export (NUTRI-034)
Portabilidad RGPD: todos los datos del usuario autenticado. Nunca incluye el
hash de contraseña, `jti`, tokens ni códigos de invitación.
```
200:     { "exported_at", "user": { id, email, name, role, subscription,
                                    consented_at, disclaimer_version,
                                    disclaimer_accepted_at, created_at },
           "profile": { ...columnas, "injuries": [], "goals": [ { ..., "phases": [] } ] } | null,
           "training_plans": [ { ...columnas, "sessions": [ { ..., "session_exercises": [ { ..., "exercise_name" } ] } ] } ],
           "nutrition_plans": [ { ...columnas, "meals": [ { ..., "recipe_name" } ] } ],
           "checkins": [ { ..., "adjustment": {} | null,
                           "review": { status, comment, decided_at } | null } ], "measurements": [],
           "substitutions": [], "completions": [], "session_feedbacks": [],
           "memberships": [ { ..., "organization_name" } ], "coach_links": [],
           "messages": [ { ..., "sent_by_me": bool } ], "notices": [],
           "notification_preferences": [], "library_favorites": [] }
```
`messages` son los que escribió el usuario y los que le escribieron sus
entrenadores. `review` solo aparece cuando el entrenador ya ha decidido.

### DELETE /users/me (NUTRI-034)
Borra la cuenta del usuario autenticado de forma física e irreversible, con todos
sus datos (ver `esquema-bd.md` → USER).
```
Body:    { "password": "..." }
204:     cuenta borrada
422:     contraseña ausente o incorrecta ("La contraseña no es correcta"), o el
         usuario es el único propietario de una organización (debe traspasarla
         o cerrarla antes)
```

---

## 2. Perfil y formulario inicial

### POST /profiles
Crea el perfil tras el formulario inicial. Uno por usuario.
```
Body:    { "age", "sex", "weight", "height", "body_fat_pct", "goal",
           "sport", "level", "days_per_week", "session_minutes", "equipment",
           "diet_prefs", "allergies", "food_aversions", "secondary_goal" }
201:     { "id", ...profile }
```
`food_aversions` (NUTRI-041, opcional): texto libre con los alimentos que no
le gustan al deportista, máx. 1000 caracteres (más → `422`). Se recorta y un
valor en blanco se guarda como `null`. Se devuelve en el perfil y lo ve el
entrenador en la ficha del cliente; de momento no filtra el generador.
`secondary_goal` (NUTRI-042, opcional): texto libre con un objetivo secundario
independiente de `goal`, máx. 120 caracteres (más → `422`). Se recorta y un valor
en blanco se guarda como `null`. Se devuelve en el perfil y lo ve el entrenador en
la ficha del cliente; no filtra el generador.
`diet_prefs` y `allergies` son **arrays de valores cerrados** (NUTRI-022):
dieta ∈ `vegetarian`, `vegan`, `gluten_free`, `lactose_free`; alergias ∈
`huevo`, `lactosa`, `frutos_secos`, `marisco`, `gluten`. Un valor fuera de
la lista → `422`. Un string suelto (no array) se ignora. Igual en
`PUT /profiles`.

`meal_times` (NUTRI-023, opcional): horario de comidas, objeto
`{ "<type>": "HH:MM" }` con `type` ∈ `breakfast`, `lunch`, `snack`, `dinner` y
hora `00:00`–`23:59`. Otra clave (`{ "brunch": "10:00" }`) u otra hora
(`{ "dinner": "25:00" }`) → `422` con mensaje i18n.

`sport` (NUTRI-049) debe ser una `key` activa de `GET /sports` (o `null`);
cualquier otro valor → `422`. Se aceptan deportes que el motor aún no
planifica (`engine_supported: false`, p. ej. `boxing`): el perfil se guarda.
Sin entrenador activo, `POST /training-plans/generate` genera un plan general
de fuerza (NUTRI-108); con entrenador activo responde `422`.

### GET /profiles/me
Devuelve el perfil del usuario.
```
200:     { "id", "user_id", ...campos,
           "meal_times": { "breakfast": "08:00", "lunch": "14:00",
                           "snack": "17:30", "dinner": "21:00" } }
```
`meal_times` siempre trae las 4 comidas: el horario por defecto
(`Meal::DEFAULT_TIMES`, horario español, **provisional**) con los cambios del
usuario encima.

### PUT /profiles
Actualiza el perfil (p. ej. cambia días disponibles o material).
```
Body:    { ...campos a modificar }
200:     { ...profile actualizado }
```
`meal_times` es **parcial** (NUTRI-023): `{ "profile": { "meal_times": { "dinner": "20:30" } } }`
cambia solo la cena y conserva el resto de cambios guardados; una comida a
`null` vuelve a su hora por defecto. Solo se regenera la semana activa
(ver §6 «Regeneración fuera del check-in») si cambió algún campo que usa el
generador: un cambio solo de `meal_times`, `food_aversions` o `secondary_goal` (o una petición
sin cambios) no regenera.

### Lesiones

```
POST   /profiles/injuries    Body: { "area", "note" }        201: { injury }
GET    /profiles/injuries                                     200: [ injuries ]
DELETE /profiles/injuries/{id}                                204
```

### Objetivos con fecha

Objetivo puntual con meta y fecha (p. ej. "10K el 30/08"), distinto del
`goal` genérico y permanente del perfil. Al crear (o cambiar `target_date`/
`event_type` de) un `Goal`, el servidor calcula y persiste automáticamente
sus fases (base/build/peak/taper, ver abajo) y devuelve un bloque
`viability` — computado, no persistido — con el aviso de plazo insuficiente
cuando aplica. `target_date` debe ser una fecha futura (422 en caso
contrario). `event_type` es texto libre (sin enum): la app ofrece `5k`, `10k`,
`half_marathon`, `marathon` y, desde NUTRI-115, `competition` («Otra prueba o
competición», primera opción para quien no corre); un tipo sin reglas propias usa
las fases y la viabilidad por defecto.

```
POST   /profiles/goals                Body: { "event_type", "target_date", "target_metric",
                                                "starting_level", "priority", "status" }   201: { goal }
GET    /profiles/goals                                                                     200: [ goals ]
PATCH  /profiles/goals/{id}           Body: { ...campos a modificar }                      200: { goal actualizado }
DELETE /profiles/goals/{id}                                                                 204
```

`goal` en las respuestas anteriores incluye:
```
{ "id", "profile_id", "event_type", "target_date", "target_metric",
  "starting_level", "priority", "status",
  "viability": { "status": "ok"|"warning", "message", "min_weeks_required",
                  "weeks_available" },
  "current_phase": { "phase_type", "starts_on", "ends_on" } | null }
```
`current_phase` es la fase del goal que contiene la fecha de hoy; `null` si
hoy cae antes de la primera fase, después de la última o el goal no tiene fases.
`viability.status: "warning"` nunca bloquea la creación/actualización del
`Goal` — es un aviso, no un error. Reparto de semanas por fase y umbral de
viabilidad por `event_type` son valores **provisionales pendientes de
validar por el experto** (ver `context/decisions/` y
`docs/05-reglas/motor-reglas.md` §5).

Fases del macrociclo de un objetivo (solo lectura — se calculan
automáticamente al crear/actualizar el `Goal`, ver NUTRI-013):

```
GET /profiles/goals/{goal_id}/phases                200: [ phases ]
GET /profiles/goals/{goal_id}/phases/{id}            200: { phase }
```

---

## 3. Catálogos (biblioteca)

Estos endpoints sirven **solo el catálogo global publicado** (NUTRI-045): un
ejercicio o una receta privados de la biblioteca de una organización (§11)
nunca aparecen en los listados y su `GET /{id}` responde `404`, **salvo**
que esté en un plan del propio usuario (NUTRI-048: su entrenador se lo ha
puesto en el calendario, §13); entonces el deportista puede abrir su ficha.

### GET /sports
Catálogo de deportes (NUTRI-049): solo los activos, ordenados por
`position` (NUTRI-115: once deportes, `gym` el primero). `name` y las etiquetas de `session_types`/`metrics` salen de
i18n (locale `es`), no de la BD. `engine_supported` indica si el motor del
MVP 1 tiene reglas propias para ese deporte (hoy `gym`, `trail`,
`road`, `strength`; `gym` se planifica como `strength`, NUTRI-115). `icon` es un nombre de glifo de Ionicons.

La app lo consume en el formulario inicial y en la edición del perfil
(NUTRI-108): pinta los deportes en el orden recibido, usa un icono genérico si
no conoce `icon` y, con `engine_supported: false`, avisa de que sin entrenador
el plan es general de fuerza y con entrenador, se lo prepara su entrenador.
```
200:     [ { "key": "boxing", "name": "Boxeo", "icon": "hand-right-outline",
             "engine_supported": false,
             "session_types": [ { "key": "bag_work", "name": "Saco" }, ... ],
             "metrics": [ { "key": "rounds", "name": "Asaltos / rondas" }, ... ] } ]
401:     sin token
```

### GET /exercises
Lista de ejercicios con filtros opcionales (query params).
```
Query:   ?sport=trail&equipment=home&level=beginner&muscle_group=pierna
200:     [ { "id", "name", "type", "muscle_group", "equipment", "sport", "level",
             "metrics", "video_url", "image_url" } ]
```
`sport` admite cualquier `key` de `GET /sports`; una clave inexistente
devuelve `[]`. Desde NUTRI-115, `sport=gym` incluye también los ejercicios de
`strength` (`Sport.content_keys`: la clave propia y la que comparte; los dos
deportes usan el mismo catálogo de fuerza, sin filas duplicadas). `sport=strength`
no incluye los de `gym`. `type` ∈ `strength`, `cardio`, `mobility`, `technique`.
`metrics` (NUTRI-049, array, puede ser `[]`) dice cómo se pauta el
ejercicio (p. ej. boxeo: `rounds`, `work_seconds`, `rest_seconds`) y es
siempre un subconjunto de las `metrics` de su deporte.

`?alternative_to={exercise_id}` (NUTRI-114) devuelve las alternativas de ese
ejercicio para «Cambiar», por nombre: mismo grupo muscular, de su deporte,
`general` o sin deporte, sin incluirlo. Si el motor puede prescribir el
ejercicio, solo salen otros que también puede prescribir («Cambiar»
no ofrece así contenido sin revisar en un plan del motor). Un ejercicio que el usuario no
puede ver → 404.

**NUTRI-026**: el detalle (`GET /exercises/{id}` y `GET /recipes/{id}`) incluye
`instructions` (texto, un paso por línea, `null` si no hay). Los listados no lo llevan.

### GET /exercises/{id}
```
200:     { ...exercise, "instructions": "Paso 1\nPaso 2" | null }
404:     no es global publicado ni está en una sesión de un plan del usuario
```

### GET /recipes
Lista de recetas con filtros opcionales. **NUTRI-022**: si el usuario
autenticado tiene perfil con `diet_prefs`/`allergies` declarados, el
listado ya excluye por defecto las recetas prohibidas (alergia presente en
cualquier ingrediente, o dieta no satisfecha) — así las alternativas de
"Cambiar" nunca muestran algo que luego `POST /meals/{id}/substitute`
rechazaría. Sin perfil o sin restricciones declaradas, sin cambios.
```
Query:   ?tags=vegetarian,gluten_free&kcal_max=600
200:     [ { "id", "name", "kcal", "protein", "carbs", "fat", "tags", "image_url" } ]
```

### GET /recipes/{id}
```
200:     { ...recipe, "base_servings", "instructions": "Paso 1\nPaso 2" | null,
             "foods": [ { "food": {...}, "quantity_g", "note" } ] }
404:     no es global publicada ni está en una comida de un plan del usuario
```

> El catálogo global se gestiona desde el **panel de administración web interno** (Rails), no hay CRUD público de él en esta API. Los entrenadores tienen su propia biblioteca privada con CRUD bajo `/organizations/{organization_id}/library/...` (NUTRI-045, §11).

---

## 4. Plan de entrenamiento

### POST /training-plans/generate
Genera el plan de la semana a partir del perfil (llama al motor de reglas).
```
Body:    { "week": 1 }   (opcional; por defecto la siguiente)
201:     { "id", "starts_on", "ends_on", "week", "status", "origin": "engine", "source_block_id": null,
             "today_day": 3, "period": "current",
             "days": [ { "day": 1, "date": "2026-12-14", "rest": false, "session_id": "uuid",
                         "session_ids": [ "uuid" ] },
                       { "day": 2, "date": "2026-12-15", "rest": true, "session_id": null, "session_ids": [] },
                       ...7 entradas ],
             "sessions": [ { "id", "day", "date", "type", "duration_minutes",
               "name", "sport", "notes", "position", "origin",
               "guide": null,   (objeto en las carreras del motor, ver abajo)
               "completed", "completed_at",
               "exercises": [ { "session_exercise_id", "exercise": {...},
                                 "sets", "reps", "rpe", "rest_seconds", "position",
                                 "duration_seconds", "distance_m", "intensity", "rounds",
                                 "notes", "metrics": {},
                                 "completed", "completed_at" } ] } ] }
```
`completed` (bool) y `completed_at` (ISO 8601 o `null`) en sesiones y ejercicios
salen de los eventos `COMPLETION` del plan (NUTRI-024), cargados en una sola
consulta.

**Guía de la sesión de carrera (NUTRI-107)** — `sessions[].guide` explica qué
hacer en una carrera del motor. La llevan todas las respuestas que devuelven el
plan con sus sesiones (`POST /training-plans/generate` y
`GET /training-plans/{id}`).
```
"guide": {
  "kind": "easy",            (easy: run | quality: run_quality)
  "provisional": true,       (valores sin validar por el experto)
  "summary": "Carrera suave: corres despacio y sin parar…",
  "intensity": { "label": "Suave", "zone": "Z2", "rpe_min": 3, "rpe_max": 4,
                 "description": "Puedes hablar con frases completas sin ahogarte." },
  "blocks": [ { "key": "warmup",   "title": "Calentamiento",     "minutes": 10, "description": "…" },
              { "key": "main",     "title": "Parte principal",   "minutes": 27, "description": "…" },
              { "key": "cooldown", "title": "Vuelta a la calma", "minutes": 8,  "description": "…" } ]
}
```
- Solo llevan guía las sesiones con `origin: "engine"`, `type` `run` o
  `run_quality`, sin ejercicios y con `duration_minutes` de al menos 10. En el
  resto (fuerza, sesiones del entrenador, sin duración) es `null`.
- Los `minutes` de los tres bloques suman `duration_minutes`.
- Se calcula al leer (`Rules::RunSessionGuide`, no se guarda), así que vale
  también para planes ya generados. Usa el nivel del perfil (sin nivel,
  principiante) y la fase del objetivo activo que cubre la fecha de la sesión
  (sin fecha, la de hoy). Valores en `05-reglas/motor-reglas.md` §4.1.1.
- Los textos llegan traducidos (i18n); el cliente no los compone.

**Calendario del plan (NUTRI-023)** — lo calcula el backend
(`Rules::PlanCalendar`); la app no deduce el día:
- El día `N` del plan es la fecha `starts_on + (N - 1)`; el plan cubre
  `starts_on..ends_on` (`ends_on = starts_on + 6`).
- `period`: `upcoming` (hoy < `starts_on`), `current` o `finished`
  (hoy > `ends_on`). `today_day` es el día del plan que cae hoy (1–7) solo en
  `current`; en otro caso `null` (un plan caducado no "da la vuelta").
- `days`: siempre 7 entradas; un día sin sesión es descanso explícito
  (`rest: true`, `session_id: null`). Cada sesión lleva su `date`.
- "Hoy" se resuelve en la zona de `X-Time-Zone` (ver Convenciones); la app
  la envía siempre con la zona del dispositivo.
- Un plan antiguo sin `starts_on` devuelve `ends_on`, `today_day`, `period`
  y las `date` a `null` y `days: []`.

NUTRI-049 / NUTRI-108: si el `sport` del perfil no es `engine_supported`
(boxeo, pádel…):
- **Sin entrenador activo**: `201` con un plan general de fuerza (la plantilla
  de fuerza, respetando las lesiones). Comportamiento **PROVISIONAL**, ver
  `05-reglas/motor-reglas.md` §4.4.
- **Con entrenador activo**: `422 { "error": "Todavía no generamos planes de
  entreno automáticos para Boxeo. …" }` y no crea nada (si además
  `engine_plans` es `false`, manda el `409` de abajo). La app conserva el plan
  de comidas generado y enseña ese mensaje en **Hoy** (al pulsar «Generar mi
  plan»).

El motor solo elige ejercicios sin deporte, `general` o de un deporte
`engine_supported`, también en el plan general. Un perfil `gym` se planifica
como `strength` (NUTRI-115) y usa también los ejercicios `strength`.

NUTRI-044: si el usuario tiene un entrenador activo que no ha activado los
planes automáticos (`coach.engine_plans: false`), responde
`409 { "error": "Tu entrenador se encarga de tus planes. Pídele a él los cambios." }`
y no crea nada. Ver §10.4.

**Planes del entrenador (NUTRI-048)** — un plan puede venir del motor o
del calendario del entrenador (§13); la forma es la misma, con campos nuevos:
- `origin` (`engine` | `coach` | `ai`, este último reservado) y
  `source_block_id` en el plan y `origin` en cada sesión: quién lo escribió y
  de qué bloque salió. Los planes del motor llevan `engine` y `null`.
- Un día puede tener **varias sesiones**: `days[].session_ids` las lista
  todas por `position`; `session_id` sigue siendo la primera (compatible).
- La sesión lleva `name`, `sport`, `notes` y `position` (en las del motor,
  `null` salvo `position: 0`); cada ejercicio, toda la pauta de un bloque
  (`duration_seconds`, `distance_m`, `intensity`, `rounds`, `notes`,
  `metrics`).
- `type` admite, además de los tipos del motor, los `session_types` de
  cualquier deporte (`GET /sports`).
- Un ejercicio de la biblioteca privada del entrenador se puede abrir con
  `GET /exercises/{id}` (§3).

### GET /training-plans
Lista los planes del usuario (historial).
```
200:     [ { "id", "starts_on", "ends_on", "week", "status", "origin", "source_block_id" } ]
```
Orden (NUTRI-048): primero los planes **ya empezados** (`starts_on <= hoy`
en la zona `X-Time-Zone`, o sin `starts_on`), el más reciente primero; después
los **próximos**, el más cercano primero. Así `list[0]` es el plan actual
aunque el entrenador haya planificado semanas por delante. Para un usuario con
solo planes del motor el orden es el de antes (`week` descendente).

### GET /training-plans/{id}
Devuelve un plan completo con sus sesiones y ejercicios (misma forma que
`generate`, con `completed`/`completed_at` en cada sesión y cada ejercicio y
los campos de calendario `today_day`, `period`, `days` y `sessions[].date`).
```
200:     { ...plan con sesiones y ejercicios }
```

**Sesión y valoración (NUTRI-054)** — `GET /training-plans/{id}` añade:
- En cada sesión: `skipped` (bool; false si está completada), `feedback`
  (`{ "rpe", "comment" }` o `null` si no hay ninguno de los dos) y
  `allow_substitutions`.
- En cada ejercicio: `prescription: [ { "key", "label", "value" } ]`, textos ya
  formateados y traducidos (rondas, duración, distancia, intensidad, RPE y
  métricas del deporte). No repite series, repeticiones ni descanso, salvo
  `sets` cuando no hay repeticiones. La app no calcula ni traduce nada.

### POST /session-exercises/{id}/substitute
Sustituye un ejercicio por otro equivalente (respeta material/nivel/lesiones). Sobrescribe la fila y registra un evento `SUBSTITUTION`.
```
Body:    { "exercise_id": "..." (opcional; si falta, el sistema propone uno),
           "reason": "..." (opcional: disliked / no_equipment / injury / no_time / other) }
200:     { ...session_exercise actualizado, "substitution_id": "..." }
404:     el ejercicio de reemplazo no es del catálogo global publicado
         (borrador, ejercicio privado de una biblioteca o id desconocido)
422:     la sesión tiene allow_substitutions: false (NUTRI-054); no se escribe nada
```
NUTRI-045 (cambio de contrato): antes se aceptaba cualquier `exercise_id`
existente, también un borrador; ahora solo uno global y `published`, para que
un deportista nunca meta en su plan contenido privado de un entrenador.

---

## 5. Plan de nutrición

### POST /nutrition-plans/generate
Genera el plan nutricional de la semana (motor de reglas: kcal y macros
objetivo + selección de recetas, ya filtradas por `diet_prefs`/`allergies`
del perfil — NUTRI-022). Si algún hueco de comida no tiene ninguna receta
elegible, se omite en vez de servir algo prohibido y aparece en
`unfilled_meals`.
```
Body:    { "week": 1 }   (opcional)
201:     { "id", "starts_on", "ends_on", "week", "target_kcal", "protein", "carbs", "fat",
             "today_day", "period", "days": [ { "day", "date" } ×7 ],
             "meals": [ { "id", "day", "date", "time", "type", "servings", "notes", "origin",
                          "recipe": {...}, "completed", "completed_at" } ],
             "intake_by_day": [ { "day", "consumed": {...}, "target": {...} } ],
             "unfilled_meals": [ { "day", "type" } ] }
409:     el entrenador del usuario prepara sus planes (NUTRI-044, ver §10.4)
```

### GET /nutrition-plans
```
200:     [ { "id", "starts_on", "ends_on", "week", "target_kcal", "origin", "source_block_id" } ]
```
Mismo orden que `GET /training-plans` (NUTRI-048): el plan actual primero.
Un plan del entrenador (`origin: coach`) puede tener los objetivos a `null`
si el cliente no tiene plan previo ni perfil completo (ver §13).

### GET /nutrition-plans/{id}
NUTRI-054: cada comida lleva además `allow_substitutions` (bool) y `kcal`
(entero: kcal de la receta × raciones; `null` si la receta no tiene kcal).

Plan completo. Cada comida lleva `completed` (bool) y `completed_at`
(ISO 8601 o `null`); `intake_by_day` resume el consumido frente al objetivo
para **cada día con comidas**, ordenado por día (NUTRI-024). Un día sin nada
marcado devuelve el consumido a cero.
```
200:     { "id", "starts_on", "ends_on", "week", "target_kcal", "protein", "carbs", "fat",
             "today_day": 3, "period": "current",
             "days": [ { "day": 1, "date": "2026-12-14" }, ...7 entradas ],
             "meals": [ { "id", "day", "date": "2026-12-16", "time": "08:00", "type",
                          "servings": 1.0, "notes": null, "origin": "engine",
                          "recipe": {...}, "completed", "completed_at" } ],
             "intake_by_day": [
               { "day": 1,
                 "consumed": { "kcal": 1240, "protein": 73.0, "carbs": 135.0, "fat": 37.5 },
                 "target":   { "kcal": 2350, "protein": 160.0, "carbs": 260.0, "fat": 70.0 } } ] }
```
- `consumed` = suma de `recipe.kcal/protein/carbs/fat × servings` (`servings`
  nulo cuenta como 1) de las comidas **marcadas del plan actual**, con la
  receta **vigente** (si hubo sustitución, sigue a la nueva). `kcal` entero;
  macros redondeados a 1 decimal.
- `target` = objetivos diarios del plan (`target_kcal`, `protein`, `carbs`, `fat`).
- Calendario (NUTRI-023): `today_day`, `period` y `days` como en
  `GET /training-plans/{id}` (sin `rest`). Cada comida lleva su `date` y su
  `time` (`"HH:MM"`: la hora propia de la comida si el entrenador la fijó,
  NUTRI-048; si no, la del `meal_times` del dueño del plan; por defecto si no
  tiene perfil). `meals` va ordenado por `day`, luego `time` y luego
  `position`.
- NUTRI-048: cada comida lleva `servings`, `notes` y `origin` (ver
  "Planes del entrenador" en §4). Una receta privada del entrenador se puede
  abrir con `GET /recipes/{id}` (§3).

### POST /meals/{id}/substitute
Sustituye la receta de una comida por otra compatible (respeta alergias y
preferencias — NUTRI-022: red de seguridad sobre el `recipe_id` recibido,
además del filtro ya aplicado en `GET /recipes`; rechaza con `422` si viola
`diet_prefs`/`allergies` del perfil). Sobrescribe la fila y registra un
evento `SUBSTITUTION`.
```
Body:    { "recipe_id": "..." (opcional; si falta, el sistema propone una),
           "reason": "..." (opcional: disliked / missing_ingredients / other) }
200:     { ...meal actualizada, "substitution_id": "..." }
404:     la receta de reemplazo no es del catálogo global publicado
         (borrador, receta privada de una biblioteca o id desconocido)
422:     la receta viola diet_prefs/allergies del perfil
422:     la comida tiene allow_substitutions: false (NUTRI-054); no se escribe nada
```
NUTRI-045 (cambio de contrato): antes se aceptaba cualquier `recipe_id`
existente, también un borrador; ahora solo una global y `published`.

---

## 5b. Marcar como hecho (NUTRI-024)

Sub-recurso `completion` sobre ejercicios, sesiones y comidas del plan.
Registra (o borra) un evento `COMPLETION` (ver `02-datos/esquema-bd.md`), que
**sobrevive a la regeneración del plan**. Idempotentes por semántica HTTP:
`PUT` repetido → `200` con el mismo estado (no duplica); `DELETE` de algo no
marcado → `200` con `completed: false`. Fila de otro usuario o inexistente →
`404`; sin token → `401`. Sin body.

### PUT /session-exercises/{id}/completion · DELETE /session-exercises/{id}/completion
Marca/desmarca un ejercicio. Marcar el **último ejercicio pendiente** de la
sesión la da por hecha (`source: auto`); desmarcar un ejercicio solo la
reabre si se había completado así (una sesión marcada a mano sigue hecha).
```
200:     { "session_exercise_id", "completed": true, "completed_at": "2026-12-16T10:00:00Z",
           "session": { "id", "completed": true, "completed_at": "..." | null } }
```

### PUT /sessions/{id}/completion · DELETE /sessions/{id}/completion
Marca/desmarca la sesión entera a mano. **No** marca ni desmarca sus
ejercicios. Una sesión sin ejercicios solo puede marcarse así.
```
200:     { "session_id", "completed": true, "completed_at": "..." | null }
```

### PUT /meals/{id}/completion · DELETE /meals/{id}/completion
Marca/desmarca una comida y devuelve el consumido de **su día** (mismo
cálculo que `intake_by_day` en `GET /nutrition-plans/{id}`).
```
200:     { "meal_id", "completed": true, "completed_at": "..." | null,
           "intake": { "day": 1,
                       "consumed": { "kcal": 1240, "protein": 73.0, "carbs": 135.0, "fat": 37.5 },
                       "target":   { "kcal": 2350, "protein": 160.0, "carbs": 260.0, "fat": 70.0 } } }
```

### PUT /sessions/{id}/feedback · DELETE /sessions/{id}/feedback (NUTRI-054)
Valoración del deportista sobre una sesión suya. `PUT` sustituye `rpe` y
`comment` enteros (ausente = `null`).
- `status: "done"` marca la sesión como completada.
- `status: "skipped"` quita la completion de la sesión (las marcas de
  ejercicios se quedan) e ignora `rpe`.

`DELETE` la devuelve a pendiente: sin completion y sin valoración.
```
Body:    { "status": "done" | "skipped", "rpe": 1..10 | null, "comment": "..." | null }   (comment máx. 1000)
200:     { "session_id", "completed", "completed_at", "skipped",
           "feedback": { "rpe", "comment" } | null }
401:     sin token
404:     la sesión no existe o es de otro usuario
422:     status, rpe o comment no válidos; no se escribe nada
```
Con §5b: completar la sesión por cualquier vía pone `skipped` a `false`;
desmarcarla borra el `rpe` y conserva el comentario.

---

## 6. Check-in y ajuste semanal

### GET /checkins/prepare
Devuelve el check-in **pre-rellenado** para bajar la fricción: `weight` de la última medida y `workouts_done` calculado desde las sesiones marcadas. El frontend lo usa para pintar el formulario.
```
200:     { "week", "weight": <última medida>, "workouts_done": <calculado>,
             "workouts_planned": <n> }
```
- `workouts_done` (entero, NUTRI-024) = nº de **días distintos** con una
  `COMPLETION` de tipo `session` (manual o `auto`) del último plan de
  entreno, contados por `plan_id`: regenerar la semana no lo baja. `0` si no
  hay nada marcado o no hay plan.

### POST /checkins
Envía el check-in semanal. El servidor lo guarda, ejecuta el motor de reglas
y devuelve el ajuste resultante. **Encola un job async** (`RegenerateWeeklyPlansJob`,
NUTRI-021) que genera la semana siguiente de `NUTRITION_PLAN`/`TRAINING_PLAN`
aplicando el ajuste de forma incremental sobre la semana anterior — la
respuesta de este endpoint no espera a esa regeneración ni cambia de forma
por ello; el cliente debe refrescar el plan activo (`GET /nutrition-plans`,
`GET /training-plans`) tras un margen razonable, no asumir que ya existe en
el mismo request-response.
```
Body (obligatorios): { "week", "weight", "energy", "hunger", "sleep",
                       "adherence", "workouts_done" }
Body (opcionales):   { "digest_bloating" (0-3), "digest_transit" (1-7 Bristol),
                       "rpe", "performance", "discomfort", "extras": {...} }
201:     { "checkin": { ...datos },
             "adjustment": { "delta_kcal", "delta_volume", "notes", "rule" } | null,
             "review": null | { "status", "comment", "delta_kcal",
                                "delta_volume", "notes", "decided_at" } }
```

#### Revisión del entrenador (`review`, NUTRI-061)
Con un entrenador activo en el momento del check-in, el ajuste **no se aplica**
hasta que el entrenador lo decide en el panel: `adjustment` es `null`, no se crea
`ADJUSTMENT` ni se encola la regeneración (con `engine_plans` `true` o `false`).
Se crea revisión aunque el motor no proponga nada. `review` es `null` para un
deportista sin entrenador y cuando el vínculo de la revisión ya no está activo.

`delta_kcal` son puntos porcentuales (`-8` = −8 %) y `delta_volume` una fracción
(`-0.3` = −30 %). La propuesta del motor **nunca** se expone al deportista.

| `status` | `comment` | `delta_kcal` / `delta_volume` | `notes` | `decided_at` |
|---|---|---|---|---|
| `proposed` (pendiente) | `null` | `null` | `null` | `null` |
| `superseded` (llegó otro check-in antes de decidir) | `null` | `null` | `null` | `null` |
| `applied` | el del entrenador o `null` | valores aplicados (`0` si no había cambio) | nota del motor o `null` | ISO 8601 |
| `modified` | ídem | valores del entrenador | `null` | ISO 8601 |
| `discarded` | ídem | `null` | `null` | ISO 8601 |

Al decidir (el deportista lo ve al volver a pedir `GET /checkins`):
- `engine_plans: true`: `applied`/`modified` crean el `ADJUSTMENT`; las tres
  decisiones encolan la regeneración de la semana siguiente a **ese** check-in
  (`discarded`, con deltas a cero).
- `engine_plans: false`: `applied`/`modified` cambian los **próximos 7 días**
  (mañana..hoy+7) como una operación de calendario `adjustment` (§13):
  raciones de las comidas y objetivos de sus planes, series (o
  `duration_minutes` en sesiones sin series) de los entrenos. Lo completado no
  cambia. `discarded` no cambia nada.
- Al desvincularse (por el cliente o el entrenador) las revisiones pendientes
  pasan a `discarded` y, si había alguna, se genera la semana siguiente como
  deportista sin entrenador.

### Regeneración fuera del check-in (NUTRI-021)
`POST /profiles/injuries`, `DELETE /profiles/injuries/:id` y
`PUT /profiles` (solo si ya existe algún plan y cambió algún campo que usa el
generador; no por `meal_times` — NUTRI-023 — ni `food_aversions` — NUTRI-041 — ni `secondary_goal` — NUTRI-042) encolan el mismo job con un
`reason` distinto: regeneran la **semana activa actual** en el momento
(sin esperar al próximo check-in), no crean una semana nueva. Una lesión
nueva/eliminada solo afecta al `TRAINING_PLAN` (exclusión de grupo
muscular); un cambio de perfil puede afectar a ambos planes. Ninguno de
estos tres endpoints cambia su payload de respuesta por esto.
Con un deporte no `engine_supported` y entrenador activo, el job regenera la
nutrición y omite el entreno, sin error (NUTRI-049); sin entrenador regenera
también el plan general de fuerza (NUTRI-108).
Con un entrenador activo y `engine_plans: false`, el job no hace nada: ni tras
el check-in ni por estos cambios (NUTRI-044, §10.4).
La «semana actual» es el primer plan del orden de la lista (empezados primero,
por fecha; NUTRI-048), y el motor nunca sobrescribe un plan con `origin` distinto
de `engine`: el job lo salta y `POST …/generate` con ese `week` → `409`.
El job reintenta hasta 5 veces con espera creciente (≈ 3 s, 18 s, 1,5 min y 4,5 min) y, agotadas, registra el error y lo envía a Sentry sin segundo ciclo de reintentos de Sidekiq (NUTRI-039, `BoundedRetries`). `ProcessCheckin` le pasa `checkin_id`, así que un reintento tardío regenera la misma semana (`checkin.week + 1`). `POST …/generate` sigue siendo síncrono.

### GET /checkins
Historial de check-ins. Cada elemento lleva `review` (ver arriba).
```
200:     [ { ...checkin, "review": null | { ... } } ]
```

### GET /adjustments
Historial de ajustes aplicados.
```
200:     [ { "id", "checkin_id", "date", "delta_kcal", "delta_volume", "notes", "rule" } ]
```

### GET /substitutions
Historial de sustituciones del usuario (depuración en MVP 1; señal de preferencia para la IA del MVP 3).
```
Query:   ?type=exercise|meal&from=2026-01-01
200:     [ { "id", "type", "entity_id", "original_id", "new_id", "reason", "source", "created_at" } ]
```

---

## 7. Medidas y progreso

### POST /measurements
Registra una medida (peso, % grasa, medidas corporales, foto).
```
Body:    { "date", "weight", "body_fat_pct", "measurements", "photo_url" }
201:     { ...measurement }
```

### GET /measurements
```
200:     [ { ...measurement } ]
```

### Avisos en la app (NUTRI-029)
Solo del usuario autenticado; el aviso de otro usuario responde 404. El backend guarda `kind` + `payload`; los textos son del cliente.
Tipos y payload: `plan_generated` `{ week }` · `checkin_processed` `{ adjustment_id|null, rule, delta_kcal, delta_volume, notes }` · `checkin_in_review` `{ checkin_id }` · `checkin_reviewed` `{ status, comment, delta_kcal, delta_volume }` · `plan_adjusted_injury` `{}` · `checkin_pending` `{ week }`.

### GET /notices
Los 50 últimos, del más reciente al más antiguo. Crea (una vez por semana) el aviso `checkin_pending` si pasó una semana desde el último check-in (o desde el perfil, sin check-ins) y es lo que ofrece `/checkins/prepare`. `POST /checkins` marca como leído el `checkin_pending` que siga sin leer. Solo tipos del deportista (NUTRI-059): los avisos del usuario como entrenador se ven en el panel `/admin` y no cuentan en `unread_count`; `PUT /notices/read_all` tampoco los marca.
```
200:     { "unread_count": 2,
           "notices": [ { "id", "kind", "payload", "read_at": null, "created_at" } ] }
```

### PUT /notices/{id}/read
```
200:     { "id", "kind", "payload", "read_at", "created_at" }
404:     aviso de otro usuario o inexistente
```

### PUT /notices/read_all
```
200:     { "unread_count": 0 }
```

### Preferencias de avisos (NUTRI-059)
Cada usuario decide, por tipo de aviso y canal (`in_app`, `email`, `push`), qué recibe. Sin fila guardada rige el valor por defecto: `in_app` activo; `email` activo en los tipos del entrenador, en el resumen diario y en `plan_assigned`, `coach_comment` y `message_new` del deportista; `push` apagado (solo el gancho hasta NUTRI-038). El punto de emisión único es `Notify`.
Tipos del deportista: los de NUTRI-029 más `plan_assigned` `{ coach_id, coach_name }` · `plan_updated` `{ coach_id, coach_name }` · `coach_comment` `{ comment, coach_id, coach_name, checkin_id }` · `message_new` `{ conversation_id, message_id, coach_client_id, coach_id, coach_name, session_id, meal_id }` (NUTRI-060, lo emite `Messages::Send`).
Tipos del entrenador (los reciben cuentas de entrenador y miembros de una organización): `checkin_received` `{ client_id, client_name, coach_client_id, checkin_id, week }` · `session_completed` / `session_skipped` `{ ..., session_id, session_name, rpe }` · `injury_reported` `{ ..., injury_id, area }` · `client_inactive` `{ ..., days }` · `invitation_accepted` `{ coach_client_id, client_id, client_name }` · `message_new` `{ conversation_id, message_id, coach_client_id, client_id, client_name }` (NUTRI-060) · `generation_done` (sin emisor aún) · `plan_export_ready` `{ client_id, client_name, coach_client_id, plan_export_id }` (NUTRI-039: un PDF largo del panel está listo; solo entrenador, `in_app` activo y `email` apagado por defecto) · `daily_digest` (solo preferencia: email diario a las 08:00 con los avisos sin leer de las últimas 24 h).
Los avisos del entrenador son filas de `notices` de su usuario: `GET /notices` no cambia y el panel `/admin/panel/notices` los muestra.

### GET /notification_preferences
```
200:     { "preferences": [ { "kind": "plan_assigned",
                              "channels": { "in_app": true, "email": true, "push": false } } ] }
         Tipos del deportista para todos, más los del entrenador (y daily_digest)
         si el usuario es entrenador o miembro de una organización. Valores por defecto resueltos.
         La app del deportista oculta los tipos del entrenador (se gestionan en /admin).
401:     sin token
```

### PUT /notification_preferences
```
Body:    { "preferences": [ { "kind", "channel", "enabled": true } ] }
200:     igual que GET (guarda todas las entradas o ninguna)
422:     kind o channel desconocido, enabled no booleano o cuerpo mal formado
```

### GET /progress
Series temporales para las gráficas de evolución (agrega peso, adherencia, rendimiento…).
```
Query:   ?from=2026-01-01&to=2026-03-01
200:     { "weight": [ { "date", "value" } ],
             "adherence": [ ... ],
             "performance": [ ... ],
             "energy": [ ... ],
             "digest_bloating": [ ... ],
             "fiber_per_day": [ ... ], "plants_per_week": [ ... ] }
```
> Las series de microbiota (`fiber_per_day`, `plants_per_week`, fermentados) solo aparecen cuando hay dato. Ver `06-microbiota/`.

**Racha y cumplimiento (NUTRI-025).** La respuesta incluye además la clave `compliance`, siempre sobre las últimas 8 semanas ISO hasta hoy (según `X-Time-Zone`; sin cabecera, la zona de la aplicación), **independiente de `from`/`to`**. Regla provisional en `05-reglas/motor-reglas.md` §3.5.
```
"compliance": {
  "streak": 5,                       // días cumplidos seguidos hasta hoy (ayer si hoy está pending); puede superar las 8 semanas (tope 365)
  "week": [ { "date": "2026-12-14", "status": "fulfilled|missed|pending|none|future" } ],  // 7, lun–dom actual
  "weeks": [ { "week_start": "2026-10-26", "planned_days": 5, "fulfilled_days": 4,
               "percent": 80,        // null si planned_days = 0 (solo cuenta días ya cerrados o cumplidos)
               "workouts_planned": 3, "workouts_done": 3 } ],  // 8, de la más antigua a la actual
  "workouts_done": 21,               // total de las 8 semanas
  "has_data": true                   // false si no hay ningún día planificado en la ventana
}
```

---

## 8. Exportar a PDF (NUTRI-039)

Los endpoints antiguos `GET /training-plans/{id}/pdf` y `GET /nutrition-plans/{id}/pdf` no existen: el PDF es **un solo documento A4** (entreno, dieta y lista de la compra) de un rango de fechas.

### GET /plans/pdf
El plan del usuario autenticado (solo el suyo) como PDF, para abrirlo o compartirlo desde la app.
```
Query:   ?from=2026-12-14&to=2026-12-20&include=all
           from      AAAA-MM-DD. Por defecto, el lunes de la semana actual en la zona de X-Time-Zone
           to        AAAA-MM-DD, incluido. Por defecto, from + 6
           include   all (por defecto) | training | nutrition
200:     application/pdf
         Content-Disposition: inline; filename="plan-2026-12-14.pdf"
401:     sin JWT
422:     { "error": "mensaje traducido" }
```
- **Máximo 7 días** (`to - from + 1`); un rango mayor responde 422. Los rangos largos solo se piden desde el panel.
- Casos de 422: fechas con formato no válido, `to` anterior a `from`, más de 7 días, `include` desconocido, y **nada planificado** en el rango (no se genera fichero).
- Con planes solapados, cada día usa el plan que lo cubre con `starts_on` más reciente (luego `created_at`): los ítems del motor de los otros planes se omiten; los del entrenador, nunca.
- Una comida con un alérgeno actual del cliente sale solo como «no incluida: contiene X»: sin receta, ni cantidades, ni totales, ni lista de la compra.
- Con `include` distinto de `training`, el PDF añade la lista de la compra (gramos por alimento y semana del rango).

### Exportación desde el panel (sin API `/v1`)
El entrenador exporta desde `/admin/panel` (sesión web, no JWT), hasta **92 días**, con la tabla `plan_exports` (`esquema-bd.md` → PLAN_EXPORT):
```
GET  /admin/panel/clients/:client_id/plan_exports/new            formulario (rango y contenido)
POST /admin/panel/clients/:client_id/plan_exports                crea la exportación y muestra su tarjeta (422: el formulario)
GET  /admin/panel/clients/:client_id/plan_exports/:id            tarjeta; se refresca sola mientras está en curso
GET  /admin/panel/clients/:client_id/plan_exports/:id/download   el PDF (?disposition=attachment para descargarlo)
```
- Hasta 7 días se genera en la misma petición; más largo lo hace `PlanExportJob` y, al terminar, avisa al entrenador con `plan_export_ready`.
- Permiso: leer el calendario del cliente (`view_clients`; el ayudante también). El vínculo se busca primero con su scope: un cliente fuera de alcance o de otra organización responde 404 en las cuatro rutas.
- El fichero se sirve desde el controlador tras comprobar la política, nunca con una URL firmada de Active Storage, y con `Cache-Control: no-store`. Caduca a los 7 días.

## 9. Plataforma del entrenador: organizaciones, miembros e invitaciones (NUTRI-043)

Base del panel del entrenador (MVP 4, ver `11-plataforma-entrenador/vision.md`).
Una **organización** es el negocio del entrenador: un entrenador solo es una
organización de una persona; un club tiene varios miembros. Cada miembro tiene
un rol: `owner` (propietario), `coach` (entrenador) o `assistant` (asistente).

**Permisos.** Qué puede hacer cada rol está definido en un único sitio, la
matriz `Organizations::PermissionMatrix` (default provisional de la visión,
pendiente de validar con entrenadores reales). Las policies de Pundit la leen.
Reglas comunes a todos los endpoints de esta sección:

- **No miembro → `404`.** Una organización de la que no formas parte no existe
  para ti (primero se acota a tus organizaciones y luego se autoriza).
  Lo mismo para una membresía o invitación de otra organización.
- **Miembro sin permiso → `403`** (`"No tienes permiso para esta acción"`).
- Sin token → `401`, salvo `GET /invitations/{token}`, que es público.
- Los bodies se aceptan anidados (`{ "organization": { ... } }`) o planos
  (`{ "name": ... }`).

| Acción | `owner` | `coach` | `assistant` |
|---|---|---|---|
| Ver mis organizaciones y su ficha | sí | sí | sí |
| Ver la lista de miembros | sí | sí | sí |
| Renombrar la organización | sí | no | no |
| Cambiar el rol de un miembro o quitarlo | sí | no | no |
| Listar, crear y revocar invitaciones | sí | no | no |
| Ver clientes (`view_clients`, §10, §13; en la web, Inicio del panel) | todos | los suyos | los asignados |
| Ver la ficha de un cliente: perfil, check-ins y progreso (`view_client_data`; en la web, ficha del panel, §14) | todos | los suyos | los asignados, solo lectura |
| Invitar clientes (`invite_clients`) | sí | sí | no |
| Planes automáticos, archivar y asistentes de un cliente (`assign_plans`) | todos | los suyos | no |
| Pasar un cliente a otro entrenador (`reassign_clients`) | sí | no | no |
| Crear y editar en la biblioteca y los bloques (`edit_library`, §11, §12) | sí | sí | solo borradores |
| Publicar y borrar en la biblioteca y los bloques (`publish_library`, §11, §12) | todo | lo que creó | no |

El resto de celdas de la matriz (IA, estilos de imagen) ya están definidas,
pero solo se aplicarán cuando existan sus endpoints.

### 9.1 Organizaciones

**Organización (JSON).** `role` es el rol de quien hace la petición:
```
{ "id", "name", "role": "owner" | "coach" | "assistant", "created_at" }
```

#### GET /organizations
Mis organizaciones (las de mis membresías), de la más antigua a la más reciente.
```
200:     [ { ...organization } ]          ([] para un deportista)
```

#### GET /organizations/{id}
Cualquier miembro.
```
200:     { ...organization }
404:     no soy miembro o no existe
```

#### PATCH /organizations/{id}
Renombra la organización. Solo `owner`.
```
Body:    { "organization": { "name": "Club Trail Norte" } }
200:     { ...organization }
403:     soy coach o assistant
404:     no soy miembro
422:     nombre vacío o de más de 120 caracteres
```

### 9.2 Miembros

**Membresía (JSON):**
```
{ "id", "organization_id", "role": "owner" | "coach" | "assistant",
  "user": { "id", "name", "email" }, "created_at" }
```

#### GET /organizations/{organization_id}/memberships
Lista de miembros, por fecha de alta. Cualquier miembro.
```
200:     [ { ...membership } ]
404:     no soy miembro
```

#### PATCH /organizations/{organization_id}/memberships/{id}
Cambia el rol de un miembro. Solo `owner`. Un owner puede cambiar su propio
rol si queda otro owner.
```
Body:    { "membership": { "role": "owner" | "coach" | "assistant" } }
200:     { ...membership }
403:     no soy owner
404:     no soy miembro, o la membresía es de otra organización
422:     rol inválido, o es el último owner y se le quita el rol
         ("La organización debe tener al menos un propietario")
```

#### DELETE /organizations/{organization_id}/memberships/{id}
Quita a un miembro de la organización (borra la membresía; la cuenta del
usuario sigue existiendo). Solo `owner`.
```
204:     sin body
403:     no soy owner
404:     no soy miembro, o la membresía es de otra organización
422:     es el último owner
```

### 9.3 Invitaciones de miembros

El owner invita a alguien por email como `coach` o `assistant`. La invitación
caduca a los **7 días**. **Todavía no se envía email**: la respuesta de creación
devuelve el `token` y el owner lo comparte (el email llegará con el ticket de
notificaciones). En la web `/admin` se comparte como enlace
(`/admin/invitations/:token`, NUTRI-100), una página HTML que no forma parte de
esta API. Las invitaciones de **clientes** son otro flujo (§10).

**Invitación (JSON, solo para el owner; incluye el `token`):**
```
{ "id", "organization_id", "email", "role": "coach" | "assistant",
  "status": "pending" | "accepted" | "revoked" | "expired",
  "token", "expires_at", "invited_by_id", "created_at" }
```
`invited_by_id` es `null` si la invitó el staff de Nutriforma en modo soporte desde el panel web (NUTRI-075).

#### GET /organizations/{organization_id}/invitations
Invitaciones **pendientes** (ni aceptadas, ni revocadas, ni caducadas). Solo `owner`.
```
200:     [ { ...invitation } ]
403:     no soy owner
404:     no soy miembro
```

#### POST /organizations/{organization_id}/invitations
Crea una invitación. Solo `owner`. Si ya había una pendiente para el mismo
email en esta organización, se revoca y queda solo la nueva.
```
Body:    { "invitation": { "email": "ana@ejemplo.com", "role": "coach" | "assistant" } }
201:     { ...invitation }
403:     no soy owner
404:     no soy miembro
422:     email inválido, rol distinto de coach|assistant,
         o el email ya es de un miembro
```

#### DELETE /organizations/{organization_id}/invitations/{id}
Revoca una invitación. Solo `owner`. La fila se conserva como histórico.
```
204:     sin body
403:     no soy owner
404:     no soy miembro, o la invitación es de otra organización
422:     la invitación ya no está pendiente (aceptada, revocada o caducada)
```

#### GET /invitations/{token}
**Público.** Vista previa para quien tiene el enlace: a qué organización le
invitan, con qué rol y para qué email. No repite el token.
```
200:     { "organization_name", "role", "email",
           "status": "pending" | "accepted" | "revoked" | "expired", "expires_at" }
404:     token desconocido
```

#### POST /invitations/{token}/accept
El usuario autenticado acepta la invitación: entra en la organización con el
rol de la invitación y su cuenta pasa a `role: coach` (cuenta profesional).
Para quien aún no tiene cuenta, el mismo efecto se consigue registrándose con
`invitation_token` (§1).
```
201:     { "membership": { ...membership }, "organization": { ...organization } }
401:     sin token
404:     token desconocido
422:     caducada ("La invitación ha caducado"), revocada ("La invitación ha sido revocada"),
         ya usada ("La invitación ya se ha usado"), para otro email
         ("La invitación es para otro email", comparación sin mayúsculas),
         ya soy miembro ("Ya eres miembro de esta organización"),
         o soy cliente activo de esa organización (NUTRI-044: "Eres cliente de esta
         organización: desvincúlate antes de unirte como miembro")
```

---

## 10. Clientes del entrenador: vínculo e invitaciones (NUTRI-044)

Un **cliente** es un deportista vinculado a un entrenador de una organización.
El vínculo vive en `coach_clients` y **la propia fila es la invitación**:
`invited` (hay código, aún sin cliente) → `active` (alguien aceptó el código)
→ `archived` (invitación revocada, cliente archivado por el entrenador o
desvinculado por el cliente). Las filas archivadas se conservan como
histórico. Un usuario tiene como mucho **un entrenador activo**.

- **Código:** 8 caracteres de `ABCDEFGHJKLMNPQRSTUVWXYZ23456789` (sin 0/O ni
  1/I), sin distinguir mayúsculas. Enlace `nutriforma://join/<code>` (en web,
  `/join/<code>`). Caduca a los **7 días**.
- **Con email**, solo puede aceptarla esa cuenta (comparación sin
  mayúsculas). **Sin email**, cualquiera que tenga el código.
- **Todavía no se envía email** (NUTRI-059): el entrenador comparte el código
  o el enlace de la respuesta.
- Reglas de permisos de §9 (no miembro → `404`, sin permiso → `403`). Un
  cliente fuera de tu alcance (de otro entrenador o de otra organización)
  también es `404`. Bodies planos (`{ "email": ... }`) o anidados
  (`{ "client": { ... } }`).

### 10.1 Lado de la organización

**Cliente (JSON):**
```
{ "id", "organization_id",
  "status": "invited" | "active" | "archived",
  "coach":  { "id", "name", "email" },
  "client": { "id", "name", "email" } | null,     (null mientras está invited)
  "email": "luis@ejemplo.com" | null,              (email de la invitación; null si es solo código)
  "code": "K7PX9QAM" | null,                       (solo con status invited)
  "invite_url": "nutriforma://join/K7PX9QAM" | null, (solo con status invited)
  "expires_at": "..." | null,                      (solo con status invited)
  "expired": false,
  "engine_plans": false,
  "assistant_ids": [ "uuid" ],
  "accepted_at", "archived_at", "created_at" }
```

Alcance (`view_clients`): el `owner` ve todos los clientes de la
organización; un `coach`, los suyos; un `assistant`, los que tiene asignados.

#### GET /organizations/{organization_id}/clients
Clientes a mi alcance, del más reciente al más antiguo.
```
Query:   ?status=invited,active   (por defecto invited+active; admite archived.
                                   Los valores desconocidos se ignoran)
200:     [ { ...client } ]
404:     no soy miembro
```

#### POST /organizations/{organization_id}/clients
Invita a un cliente. `owner` y `coach`. El entrenador es quien invita, salvo
que el `owner` indique otro con `coach_id` (debe ser `owner` o `coach` de la
organización). Si ya había una invitación abierta para el mismo email, se
archiva y queda solo la nueva: la del propio entrenador, o cualquiera de la
organización si invita el `owner`. Un `coach` nunca anula la invitación de un
compañero.
```
Body:    { "email": "luis@ejemplo.com",   (opcional; sin email, invitación solo por código)
           "coach_id": "uuid" }           (opcional; distinto de mí → solo owner)
201:     { ...client }                     (con code, invite_url y expires_at)
403:     soy assistant, o soy coach y pido otro coach_id
404:     no soy miembro
422:     email inválido, email de un miembro ("Ese email pertenece a un miembro de la organización"),
         email de un cliente activo ("Ese email ya es de un cliente de la organización"),
         o coach_id que no es owner/coach ("El entrenador debe ser propietario o entrenador de la organización")
```

#### GET /organizations/{organization_id}/clients/{id}
```
200:     { ...client }
404:     no soy miembro, o el cliente no está a mi alcance
```

#### PATCH /organizations/{organization_id}/clients/{id}
Cambia el entrenador (`coach_id`, solo `owner`: `reassign_clients`) o activa
los planes automáticos del motor (`engine_plans`, `assign_plans`). Se aplican
juntos o ninguno; un valor ausente o `null` no cambia nada.
```
Body:    { "coach_id": "uuid", "engine_plans": true }   (ambos opcionales)
200:     { ...client }
403:     sin permiso (assistant; coach que cambia coach_id)
404:     no soy miembro, o el cliente no está a mi alcance
422:     cliente archivado ("El cliente está archivado"), o coach_id que no es owner/coach
```

#### POST /organizations/{organization_id}/clients/{id}/archive
Archiva. Sobre una invitación (`invited`) la **revoca**: el código deja de
funcionar. Sobre un cliente activo, termina la relación.
```
200:     { ...client }                     (status archived)
403:     sin permiso
404:     no soy miembro, o el cliente no está a mi alcance
422:     ya estaba archivado
```

#### PUT /organizations/{organization_id}/clients/{id}/assistants/{user_id}
#### DELETE /organizations/{organization_id}/clients/{id}/assistants/{user_id}
Asigna o quita un asistente. Ambos son idempotentes. El asistente debe ser
miembro `assistant` de la organización.
```
200:     { ...client }                     (con assistant_ids actualizado)
403:     sin permiso
404:     no soy miembro, o el cliente no está a mi alcance
422:     (PUT) cliente archivado, o la persona no es assistant ("La persona debe ser asistente de la organización")
```

### 10.2 Lado del cliente

#### GET /coach
Mi entrenador activo y las invitaciones abiertas dirigidas a mi email.
```
200:     { "coach": { "id", "coach_name", "organization_name",
                      "engine_plans", "since" } | null,
           "pending_invitations": [ { "code", "coach_name",
                                      "organization_name", "expires_at" } ] }
```
`pending_invitations`: invitaciones `invited`, sin caducar y con `email`
igual al mío. Las de solo código no aparecen (hay que escribir el código).

#### DELETE /coach
Me desvinculo: el vínculo activo pasa a `archived`. Mis datos, perfil y
planes siguen siendo míos.
```
204:     sin body
404:     no tengo entrenador activo
```

#### GET /client-invitations/{code}
**Público.** Vista previa para quien tiene el código o el enlace. El token es
opcional: si llega uno válido, `viewer_relation` indica que quien mira no puede
aceptar la invitación (NUTRI-105): `"own"` (es el entrenador que invita) o
`"member"` (otro miembro de la organización). Es `null` para cualquier otro
usuario, sin token o con un token inválido, caducado o revocado (nunca `401`).
```
200:     { "coach_name", "organization_name", "email": "..." | null,
           "status": "invited" | "active" | "archived" | "expired", "expires_at",
           "viewer_relation": "own" | "member" | null }
404:     código desconocido
```

#### POST /client-invitations/{code}/accept
El usuario autenticado pasa a ser cliente de ese entrenador. Para quien aún no
tiene cuenta, lo mismo se consigue registrándose con `invitation_code` (§1).
```
201:     { "coach": { "id", "coach_name", "organization_name", "engine_plans", "since" } }
401:     sin token
404:     código desconocido
422:     ya usada o revocada ("Esta invitación ya no está disponible"),
         caducada ("La invitación ha caducado"),
         para otro email ("La invitación es para otro email"),
         soy miembro de esa organización ("Eres miembro de esta organización: no puedes ser su cliente"),
         quien invitó ya no es owner ni coach de la organización ("La persona que te
         invitó ya no es entrenador de esta organización"),
         o ya tengo entrenador ("Ya tienes un entrenador. Desvincúlate antes de aceptar otro")
```

### 10.3 Bajas y cuentas borradas

- **Un entrenador sale de la organización:** sus clientes siguen vinculados a
  él; el `owner` puede pasarlos a otro entrenador con `PATCH` (`coach_id`).
- **Un asistente sale de la organización:** pierde sus asignaciones de
  clientes (no las recupera si vuelve a entrar).
- **Se borra la cuenta del entrenador o del cliente:** se borran sus vínculos.
  Si se borra la de quien invitó, el vínculo sigue y `invited_by_id` queda a
  `null`.
- **Invitó el staff en modo soporte** (panel web, NUTRI-075): el vínculo nace
  con `invited_by_id` a `null` y el `coach_id` que eligió el staff (un `owner`
  o `coach` de la organización).

### 10.4 Planes de un cliente con entrenador

Mientras el usuario tenga un entrenador activo con `engine_plans: false` (por
defecto), el motor **no genera planes** para él: `POST /training-plans/generate`
y `POST /nutrition-plans/generate` responden `409` y el job semanal
(`RegenerateWeeklyPlansJob`) lo salta. Sus planes anteriores se conservan. Si
el entrenador activa `engine_plans`, todo vuelve a funcionar como para un
deportista sin entrenador. El check-in, las medidas y el progreso no cambian.
El entrenador escribe los planes del cliente desde su calendario (§13,
NUTRI-048); el deportista los lee con los mismos endpoints de §4 y §5.

---

## 11. Biblioteca del entrenador: ejercicios, recetas y alimentos (NUTRI-045)

Cada organización tiene una **biblioteca privada** de ejercicios, recetas y
alimentos junto al catálogo global. La biblioteca de una organización muestra
el **catálogo global publicado** más **todo lo suyo** (borradores incluidos).
Lo privado no lo ve ninguna otra organización ni ningún deportista: los
generadores, `GET /exercises`, `GET /recipes` y las sustituciones solo leen
el catálogo global (§3, §4, §5).

> El panel web del entrenador (`/admin/panel/library/exercises`, NUTRI-051)
> usa los mismos servicios, consultas y permisos que estos endpoints; no cambia
> la API.

Los tres tipos comparten la misma forma de endpoints. `{kind}` es
`exercises`, `recipes` o `foods`:

```
GET    /organizations/{organization_id}/library/{kind}                 listado
GET    /organizations/{organization_id}/library/{kind}/{id}            detalle
POST   /organizations/{organization_id}/library/{kind}                 crear
PATCH  /organizations/{organization_id}/library/{kind}/{id}            editar (también PUT)
DELETE /organizations/{organization_id}/library/{kind}/{id}            borrar
POST   /organizations/{organization_id}/library/{kind}/{id}/duplicate  duplicar
PUT    /organizations/{organization_id}/library/{kind}/{id}/favorite   marcar favorito
DELETE /organizations/{organization_id}/library/{kind}/{id}/favorite   quitar favorito
```

**Reglas comunes:**

- Reglas de §9: no miembro → `404`; miembro sin permiso → `403`
  (`"No tienes permiso para esta acción"`); sin token → `401`.
- Un elemento fuera de la biblioteca de la organización (privado de otra
  organización, borrador global o id desconocido) → `404`.
- Un elemento **global** es visible pero de solo lectura: `PATCH`/`DELETE`
  sobre él → `403` (`"Los elementos del catálogo global son de solo lectura:
  duplícalo para editarlo"`). Para cambiarlo, se duplica.
- Bodies planos (`{ "name": ... }`) o anidados (`{ "item": { ... } }`).
- `status` ∈ `draft` | `published`. Un elemento nuevo es `draft` salvo que
  se pida otro estado.
- Si se envía `image_url`, se guarda `image_origin: "own"` (foto propia del
  entrenador).

**Permisos** (celdas `edit_library` y `publish_library` de la matriz, §9):

| Acción | `owner` | `coach` | `assistant` |
|---|---|---|---|
| Listar, ver, marcar favoritos | sí | sí | sí |
| Crear | sí | sí | solo en `draft` |
| Editar | sí | sí | solo borradores, que siguen en `draft` |
| Cambiar `status` (publicar / despublicar) | todo | lo que creó | no |
| Borrar | todo | lo que creó | no |
| Duplicar | sí | sí | sí (la copia es `draft`) |

- Un `coach` puede crear directamente en `published` (lo crea él).
- Un elemento sin creador (`created_by_id: null`, p. ej. porque se borró la
  cuenta) solo lo publica o borra el `owner`.
- Pedir un `status` igual al actual no cuenta como cambio de estado.

**Elemento (JSON).** Campos de su catálogo más los de la biblioteca:
```
Ejercicio: { "id", "name", "type", "muscle_group", "equipment", "sport", "level",
             "metrics", "video_url", "instructions", "image_url", "image_origin", "image_credit", ...comunes }
Receta:    { "id", "name", "base_servings", "instructions", "kcal", "protein", "carbs",
             "fat", "fiber_g", "tags", "image_url", "image_origin", "image_credit",
             "allergens", ...comunes }
             (detalle: además "foods": [ { "food": {...}, "quantity_g", "note" } ])
Alimento:  { "id", "name", "kcal_100g", "protein_100g", "carbs_100g", "fat_100g",
             "fiber_100g", "allergens", "tags", "household_unit", ...comunes }
Comunes:   "status": "draft" | "published",
           "origin": "global" | "organization",
           "organization_id": "uuid" | null,      (null en los globales)
           "created_by_id": "uuid" | null,
           "copied_from_id": "uuid" | null,        (origen de un duplicado)
           "favorite": true | false,               (de quien hace la petición)
           "updated_at"
```
`allergens` de una receta es la unión de los alérgenos de sus alimentos.

#### GET /organizations/{organization_id}/library/{kind}
Catálogo global publicado + elementos de la organización, ordenados por
nombre. Cualquier miembro. Todos los filtros son opcionales.
```
Query comunes:  ?q=avena              (contiene, sin distinguir acentos ni mayúsculas)
                &status=draft         (draft | published)
                &origin=organization  (global | organization)
                &favorites=true       (solo mis favoritos)
Ejercicios:     &sport=trail&muscle_group=pierna&equipment=home&level=beginner&type=strength
                (coincidencia exacta; `sport=gym` incluye también los de `strength`, NUTRI-115)
Recetas:        &tags=vegetarian,gluten_free      (tiene todas)
                &exclude_allergens=gluten,lactosa (ningún alimento con alguno de ellos)
                &kcal_min=300&kcal_max=600        (por ración, inclusivos; también
                                                   protein_, carbs_, fat_ _min/_max)
                &meal_type=breakfast              (franja, NUTRI-052: breakfast | lunch |
                                                   dinner | snack; ver abajo)
Alimentos:      &tags=...&exclude_allergens=...
200:     [ { ...item } ]           (un status, origin o meal_type desconocido devuelve [])
404:     no soy miembro
```
- **Franja de una receta** (`meal_type`, NUTRI-052): las etiquetas
  `breakfast`, `lunch`, `dinner` y `snack` (`Recipe::MEAL_TAGS`, los mismos
  valores que `meal_type` en las comidas) dicen en qué franjas encaja una
  receta. El filtro devuelve las recetas con esa etiqueta **o sin ninguna
  etiqueta de franja** (una receta sin etiquetar encaja en cualquier
  franja). Se combina con el resto de filtros (p. ej. `tags=vegan`).

#### GET /organizations/{organization_id}/library/{kind}/{id}
Cualquier miembro. Una receta incluye sus `foods`.
```
200:     { ...item }
404:     no soy miembro, o el elemento no está en la biblioteca de la organización
```

#### POST /organizations/{organization_id}/library/{kind}
Crea un elemento privado de la organización, con `created_by_id` = yo.
```
Body ejercicio: { "name", "type", "muscle_group", "equipment", "sport", "level",
                  "metrics": [...], "video_url", "instructions", "image_url", "image_credit", "status" }
Body receta:    { "name", "base_servings", "instructions", "tags": [...],
                  "image_url", "image_credit", "status",
                  "foods": [ { "food_id": "uuid", "quantity_g": 80, "note": "en copos" } ] }
Body alimento:  { "name", "kcal_100g", "protein_100g", "carbs_100g", "fat_100g",
                  "fiber_100g", "allergens": [...], "tags": [...], "household_unit", "status" }
201:     { ...item }
403:     sin permiso (assistant que pide status published)
404:     no soy miembro
422:     validación (p. ej. nombre vacío, base_servings no positivo, alérgeno desconocido,
         alimento fuera de la biblioteca o lista foods mal formada)
```
- **Recetas.** Los macros por ración (`kcal`, `protein`, `carbs`, `fat`,
  `fiber_g`) **siempre se calculan** a partir de los alimentos: Σ(valor por
  100 g × `quantity_g` / 100) / `base_servings`; `kcal` entero, gramos con un
  decimal. Si el cliente los envía, se ignoran. Cada `food_id` debe estar en
  la biblioteca de la organización (global publicado o propio) → si no, `422`.
- **Alimentos.** `source` siempre es `own`. `allergens` solo admite los
  valores cerrados del perfil: `huevo`, `lactosa`, `frutos_secos`,
  `marisco`, `gluten`. Si cambian sus valores por 100 g, se recalculan los
  macros de las recetas privadas que lo usan.

#### PATCH /organizations/{organization_id}/library/{kind}/{id}
Mismo body que `POST`; solo cambia lo que se envía. En recetas, `foods`
**sustituye** todos los ingredientes: si falta, se conservan; `[]` los vacía;
un valor mal formado (`null`, un objeto suelto, entradas sin `food_id`) →
`422`. Los macros se recalculan siempre.
```
200:     { ...item }
403:     elemento global (solo lectura), o sin permiso (assistant sobre un elemento
         publicado o que pide publicar; coach que cambia el status de algo que no creó)
404:     no soy miembro, o el elemento no está en la biblioteca de la organización
422:     validación
```

#### DELETE /organizations/{organization_id}/library/{kind}/{id}
Necesita `publish_library` (owner: todo; coach: lo que creó).
```
204:     sin body
403:     elemento global (solo lectura), o sin permiso
404:     no soy miembro, o el elemento no está en la biblioteca de la organización
422:     se está usando ("No se puede borrar: se está usando en un plan, una receta o un bloque"):
         un ejercicio en una sesión de un plan o en un bloque (§12), una receta en una
         comida o en un bloque de dieta (§12, NUTRI-047) o un alimento en una receta
```

#### POST /organizations/{organization_id}/library/{kind}/{id}/duplicate
Copia un elemento visible (global publicado o de la organización) como
**borrador privado** de la organización: `created_by_id` = yo,
`copied_from_id` = el original, mismo nombre. Una receta copia también sus
ingredientes (los alimentos globales se siguen referenciando, no se copian) y
recalcula sus macros desde sus alimentos, así que pueden diferir de los macros
introducidos a mano en la receta global. Un alimento copiado conserva su
`source` (p. ej. `usda`); pasa a `own` si se edita después. Necesita
`edit_library` (incluido `assistant`).
```
201:     { ...item }                 (status draft, origin organization)
403:     sin permiso
404:     no soy miembro, o el elemento no está en la biblioteca de la organización
422:     el alimento global tiene alérgenos en texto libre fuera de los valores
         cerrados (Profile::ALLERGIES): la copia privada no se crea (provisional)
```

#### PUT /organizations/{organization_id}/library/{kind}/{id}/favorite
#### DELETE /organizations/{organization_id}/library/{kind}/{id}/favorite
Marca o quita un favorito. Los favoritos son **por usuario** (no por
organización). Ambos son idempotentes. Cualquier miembro.
```
200:     { ...item }                 (con "favorite": true o false)
404:     no soy miembro, o el elemento no está en la biblioteca de la organización
```

### Generación con IA: sin endpoints `/v1` (NUTRI-055, provisional)

La generación de ejercicios y recetas con IA **no tiene endpoints en `/v1`**. Las
pantallas del entrenador viven en `/admin` (`/admin/panel/ai`, «Generar con IA» en la
biblioteca) y la revisión del staff en `/admin/ai_review`; ambas usan los servicios
`Ai::*` directamente, y la app es solo del deportista. Los borradores que crea la IA
aparecen en esta biblioteca (`status: draft`, `ai_origin` informado) y se editan y
publican con los endpoints de arriba. Si algún día una integración lo necesita, se
añadirá aquí.

La **generación de bloques con IA** (sesiones, semanas y programas de entreno; días y
semanas de dieta, NUTRI-056) tampoco tiene endpoints en `/v1` *(provisional)*: vive
solo en `/admin/panel/ai` y en el botón «Generar con IA» de `/admin/panel/blocks`. El
resultado es un árbol de bloques `draft` con `source: "ai"` que se edita y publica con
los endpoints de bloques (§12).

Los **estilos de imagen y sus vistas previas** (NUTRI-057) tampoco tienen endpoints en
`/v1` *(provisional)*: las pantallas de `/admin/panel/settings/image_styles` (propietario) y
`/admin/image_styles` (staff, estilos globales) usan los servicios `Images::*` directamente.
Las imágenes generadas se guardan en Active Storage y no se exponen por la API.

La **generación de imágenes de recetas y ejercicios** (NUTRI-058) tampoco tiene endpoints en
`/v1` *(provisional)*: solo se genera, revisa y aprueba desde `/admin` (panel: `/admin/panel/library/images`,
la acción por lotes de las listas y el panel «Imagen con IA» de cada ficha; staff: `/admin/item_images`
para el catálogo global) con los servicios `Images::StartItem`, `StartBatch`, `Approve` y `Discard`.
El resultado es un borrador: la receta o el ejercicio no cambia hasta que se aprueba. El
deportista no ve ninguna novedad en el contrato: al aprobar, el elemento recibe `image_url`
(URL absoluta y permanente del fichero guardado), `image_origin: "ai"` e `image_credit` («IA ·
proveedor modelo»), y `GET /v1/recipes/:id` y `GET /v1/exercises/:id` (y los planes que los
incluyen) devuelven ese `image_url` como cualquier otro. Un borrador sin aprobar nunca sale por la API.

---

## 12. Bloques del entrenador: entrenamiento (NUTRI-046) y dieta (NUTRI-047)

Un **bloque** es una plantilla reutilizable de la organización. Hay seis tipos
(`kind`), tres de entrenamiento y tres de dieta:

- `training_session` — **sesión**: una lista ordenada de ejercicios con su
  pauta.
- `training_week` — **semana**: sesiones guardadas colocadas en los días
  0–6.
- `training_program` — **programa**: semanas (o programas) colocados en
  desfases de semana completa (0, 7, 14…).
- `meal` — **comida** (NUTRI-047): una o varias recetas con sus raciones;
  una comida reutilizable suelta.
- `nutrition_day` — **día de nutrición** (NUTRI-047): las recetas de un
  día, cada una con su tipo de comida (`meal_type`); las comidas del día
  salen de agrupar las recetas por tipo. Es un bloque hoja: no se compone de
  bloques `meal`.
- `nutrition_week` — **semana de nutrición** (NUTRI-047): días de nutrición
  guardados colocados en los días 0–6, como mucho uno por día.

> El panel web del entrenador (`/admin/panel/blocks`, editores de sesión,
> semana y programa, NUTRI-051) usa los mismos servicios, consultas y permisos
> que estos endpoints (incluido el `409` por `version`); no cambia la API.

La composición es **por referencia**: una semana no copia sus sesiones (ni
sus días), las apunta. Si se edita una sesión, cambian todas las semanas y
programas que la usan. Así, un programa de 4 semanas hecho con 3 sesiones
guardadas no repite ningún ejercicio. Los bloques de una organización son
**privados** y no los ve ningún deportista. Se aplican al calendario de un
cliente como copia (§13, NUTRI-048).

**Plantillas de Nutriforma** (NUTRI-114). Además de los suyos, cada
organización ve los bloques **globales publicados**: plantillas por deporte y
de dieta que mantiene el equipo en ficheros versionados
(`backend/db/catalog/templates`), con `organization_id: null` y
`origin: "global"`. Son de **solo lectura**: se listan con `origin`, se ven,
se duplican, se escalan a una copia y se aplican a un cliente, pero no se
editan ni se borran (`403`) y no pueden colocarse dentro de un bloque propio
(`422`); para eso, se duplican. Una plantilla retirada (`draft`) es `404`. La
API no puede crear bloques globales.

Los **totales de kcal y macros** de los bloques de dieta los calcula el
backend al leer, a partir de los macros por ración de cada receta (nunca se
guardan: los macros de una receta propia pueden cambiar después). El
frontend no calcula nada.

```
GET    /organizations/{organization_id}/blocks                    listado
GET    /organizations/{organization_id}/blocks/{id}               detalle
POST   /organizations/{organization_id}/blocks                    crear
PATCH  /organizations/{organization_id}/blocks/{id}               editar (también PUT)
DELETE /organizations/{organization_id}/blocks/{id}               borrar
POST   /organizations/{organization_id}/blocks/{id}/duplicate     duplicar
POST   /organizations/{organization_id}/blocks/from_session       guardar una sesión de un cliente
POST   /organizations/{organization_id}/blocks/from_plan_day      guardar un día de dieta de un cliente (NUTRI-047)
POST   /organizations/{organization_id}/blocks/{id}/scale         escalar a un objetivo de kcal (NUTRI-047)
GET    /organizations/{organization_id}/blocks/{id}/schedule      calendario expandido (solo entrenamiento)
```

**Reglas comunes:**

- Reglas de §9: no miembro → `404`; miembro sin permiso → `403`
  (`"No tienes permiso para esta acción"`); sin token → `401`.
- Un bloque de otra organización, una plantilla global en `draft` o un id
  desconocido en la URL → `404`. Editar, borrar o escalar en sitio una
  plantilla global publicada → `403` (`"Las plantillas de Nutriforma son de
  solo lectura: duplica el bloque para editarlo"`), sea cual sea el rol.
  En cambio, un ejercicio o un bloque **referenciado en el body** que no
  está al alcance (otra organización, fuera de la biblioteca) → `422`.
- Bodies planos (`{ "name": ... }`) o anidados (`{ "block": { ... } }`).
- `status` ∈ `draft` | `published`. Un bloque nuevo es `draft` salvo que se
  pida otro estado.
- `source` ∈ `manual` | `plan` | `ai` (solo lectura): `manual` al crearlo,
  duplicarlo o escalarlo, `plan` si viene de una sesión o de un día de dieta
  de un cliente (`from_session`, `from_plan_day`). `ai` queda reservado para
  la IA.
- Se admiten los seis tipos (NUTRI-047 abrió los de dieta).
- Sin paginación ni favoritos (pendientes).

**Permisos** (las mismas celdas que la biblioteca, §11: `edit_library` y
`publish_library`):

| Acción | `owner` | `coach` | `assistant` |
|---|---|---|---|
| Listar, ver, ver el calendario | sí | sí | sí |
| Crear (también `from_session` y `from_plan_day`) | sí | sí | solo en `draft` |
| Editar (también escalar con `in_place: true`) | sí | sí | solo borradores, que siguen en `draft` |
| Cambiar `status` (publicar / despublicar) | todo | lo que creó | no |
| Borrar | todo | lo que creó | no |
| Duplicar, escalar a una copia | sí | sí | sí (la copia es `draft`) |

- Un `coach` puede crear directamente en `published` (lo crea él).
- Un bloque sin creador (`created_by_id: null`) solo lo publica o borra el
  `owner`.
- Pedir un `status` igual al actual no cuenta como cambio de estado.
- En una plantilla global (NUTRI-114) todos los roles pueden lo mismo:
  listar, ver, ver el calendario, duplicar y escalar a una copia.

**Bloque (JSON).** El resumen se usa en el listado, en los hijos de un
bloque y en el calendario:
```
{ "id": "uuid",
  "kind": "training_session" | "training_week" | "training_program"
          | "meal" | "nutrition_day" | "nutrition_week",
  "name": "Fuerza A",
  "description": "texto" | null,
  "sport": "strength" | null,             (key de §3 GET /sports; opcional en cualquier tipo)
  "session_type": "strength" | null,      (solo en bloques de entrenamiento; tiene sentido en sesiones)
  "tags": [ "pierna" ],
  "status": "draft" | "published",
  "source": "manual" | "plan" | "ai",
  "origin": "organization" | "global",    (global: plantilla de Nutriforma, NUTRI-114)
  "organization_id": "uuid" | null,       (null en una plantilla global)
  "created_by_id": "uuid" | null,
  "copied_from_id": "uuid" | null,        (original de un duplicado o de una copia escalada)
  "source_session_id": "uuid" | null,     (sesión del plan de origen, si viene de from_session)
  "version": 3,
  "target": { "kcal": 2400, "protein": 150.0 } | null,
                                          (objetivo nutricional, NUTRI-052; solo tipos de dieta,
                                           null sin objetivo y en los de entrenamiento)
  "items_count": 2,                       (ejercicios de una sesión; recetas de una comida o un día;
                                           huecos de una semana o programa)
  "nutrition": { ... } | null,            (resumen nutricional; null en los tipos de entrenamiento)
  "created_at": "...", "updated_at": "..." }
```
**Resumen nutricional** (`nutrition`, NUTRI-047), en los tres tipos de
dieta:
```
"nutrition": {
  "totals": { "kcal": 2400, "protein": 98.5, "carbs": 300.0, "fat": 70.0, "fiber_g": 20.0 },
  "daily_average": { "kcal": 2350, ... } | null,   (solo semana; null en comida y día)
  "days_count": 7 | null,                          (solo semana; null en comida y día)
  "complete": true,
  "diet_tags": [ "vegetarian" ],
  "allergens": [ "frutos_secos" ] }
```
- `totals`: suma de cada receta × sus raciones. `kcal` en entero y los
  macros (`protein`, `carbs`, `fat`, `fiber_g`, en gramos) con un decimal;
  se suma sin redondear y se redondea al final.
- `complete: false` si alguna receta no tiene `kcal`: cuenta como 0 y el
  total se queda corto.
- `diet_tags`: las preferencias de dieta (`vegetarian`, `vegan`,
  `gluten_free`, `lactose_free`, `Profile::DIET_PREFS`) que cumplen **todas**
  las recetas del bloque, con la misma regla que el generador de planes (una
  receta vegana cuenta como vegetariana). Un bloque sin recetas → `[]`.
- `allergens`: unión ordenada de los alérgenos de sus recetas (valores
  cerrados de `Profile::ALLERGIES`: `huevo`, `lactosa`, `frutos_secos`,
  `marisco`, `gluten`). Con `diet_tags` y `allergens`, NUTRI-048 avisará al
  aplicar un bloque a un cliente con el que no encaja.
- **Semana:** `totals` es la suma de sus días; `daily_average` = `totals`
  dividido entre los **días que tiene** (no entre 7; `null` si no tiene
  ninguno); `days_count` = número de días colocados; `complete` solo si
  todos los días lo son; `diet_tags` se calculan sobre todas las recetas de
  todos sus días y `allergens` es la unión.

El **detalle** (`GET :id` y las respuestas de crear, editar, duplicar,
escalar, `from_session` y `from_plan_day`) añade `length_days` y, según el
tipo, `exercises`, `recipes` y `meals`, o `slots`:
```
Sesión:    "length_days": 1,
           "exercises": [ { "id", "position": 0, "sets": 5, "reps": "5",
                            "duration_seconds": null, "distance_m": null,
                            "intensity": null, "rest_seconds": 120, "rounds": null,
                            "notes": null, "metrics": { "rpe": 8 },
                            "exercise": { "id", "name", "type", "muscle_group",
                                          "sport", "image_url" } } ]
Comida o   "length_days": 1,
día:       "recipes": [ { "id", "position": 0, "servings": 1.5,
                          "meal_type": "breakfast" | null, "time": "08:00" | null,
                          "notes": null,
                          "recipe": { "id", "name", "kcal", "protein", "carbs", "fat",
                                      "fiber_g", "tags", "image_url", "status",
                                      "organization_id", "allergens": [ "lactosa" ] },
                          "totals": { "kcal": 540, "protein": 30.0, "carbs": 60.0,
                                      "fat": 18.0, "fiber_g": 6.0 } } ],
           "meals": [ { "meal_type": "breakfast", "time": "08:00",
                        "recipe_row_ids": [ "uuid", "uuid" ],
                        "totals": { "kcal": 720, ... } } ]
Semana o   "length_days": 28,
programa:  "slots": [ { "id", "day_offset": 0, "position": 0,
                        "child": { ...resumen del bloque hijo, con su nutrition } } ]
```
- `length_days`: una sesión, una comida y un día de nutrición duran 1 día,
  una semana (de entrenamiento o de nutrición) 7 y un programa lo que ocupan
  sus hijos (desfase más duración de cada uno) redondeado a semanas
  completas; un programa vacío, 0.
- `exercises` y `recipes` van ordenados por `position`; `slots`, por
  `day_offset` y `position`.
- `recipes[].totals`: los de esa fila (receta × raciones), redondeados igual
  que `nutrition.totals`.
- `meals`: las filas agrupadas por `meal_type` en el **orden en que aparece
  cada tipo** por primera vez; `time` es la primera hora no nula del grupo y
  `recipe_row_ids` los `id` de sus filas. En una comida sin `meal_type`, las
  filas forman un grupo con `meal_type: null`.
- El detalle de una semana de nutrición no repite las recetas de sus días:
  cada hueco trae el resumen del día, con su `nutrition`.

`allow_substitutions` (NUTRI-054) viene en el resumen y en el detalle, se
acepta al crear y editar, y lo conservan `duplicate`, `from_session` y
`from_plan_day` (este último: `true` solo si todas las comidas del día lo
permiten, salvo que se envíe).

#### GET /organizations/{organization_id}/blocks
Bloques de la organización ordenados por nombre (con `origin`, también las
plantillas globales). Cualquier miembro. Todos los filtros son opcionales; un
valor desconocido devuelve `[]`.
```
Query:  ?origin=organization           (por defecto, solo los propios; global: las plantillas
                                        publicadas de Nutriforma; all: ambos. NUTRI-114)
        &q=pierna                      (contiene, sin distinguir acentos ni mayúsculas)
        &kind=training_week,training_program   (uno o varios)
        &sport=trail&session_type=run_quality&status=draft&source=plan
                                       (coincidencia exacta; `sport=gym` incluye también los
                                        de `strength`, NUTRI-115)
        &tags=pierna,base              (tiene todas)
        &exercise_id=uuid              (sesiones que pautan ese ejercicio)
        &recipe_id=uuid                (comidas y días que usan esa receta)
        &mine=true                     (solo los que creé yo)
200:    [ { ...resumen } ]
404:    no soy miembro
```

#### GET /organizations/{organization_id}/blocks/{id}
Cualquier miembro.
```
200:    { ...detalle }
404:    no soy miembro, o el bloque no es de esta organización ni una plantilla publicada
```

#### POST /organizations/{organization_id}/blocks
Crea un bloque de la organización con `created_by_id` = yo.
```
Body:   { "kind": "training_session",          (obligatorio; no se puede cambiar después)
          "allow_substitutions": true,         (NUTRI-054; por defecto true. Sirve en sesiones, comidas y días)
          "name": "Pierna",                    (obligatorio, máx. 120)
          "description": "...",                (máx. 2000)
          "sport": "strength",                 (key activa de §3, opcional)
          "session_type": "strength",          (opcional; solo tipos de entrenamiento)
          "tags": [ "pierna" ],                (máx. 20, de hasta 40 caracteres)
          "status": "draft",
          "target": { "kcal": 2400 } | null,   (opcional; solo tipos de dieta, NUTRI-052)
          "exercises": [ ... ],                (solo sesiones)
          "recipes": [ ... ],                  (solo comidas y días de nutrición)
          "slots": [ ... ] }                   (solo semanas y programas)
201:    { ...detalle }
403:    sin permiso (assistant que pide status published)
404:    no soy miembro
422:    validación (ver reglas abajo)
```

**Objetivo nutricional** (`target`, NUTRI-052). Las kcal y gramos de macros
que se buscan con una comida, un día o una semana de nutrición (en una
semana, por día: se compara con `nutrition.daily_average`). Lo usa el panel
del entrenador para mostrar la desviación y como objetivo por defecto al
escalar:
```
"target": { "kcal": 2400,        (entero de 100 a 10 000)
            "protein": 150,      (gramos de 0 a 1 000, se guardan con un decimal)
            "carbs": 250.5,
            "fat": 70 }
```
- Todas las claves son opcionales; las vacías (`null`, `""`) se descartan y
  un objeto sin ninguna equivale a `null` (sin objetivo). Se aceptan números
  en texto (`"2400"`).
- En `PATCH`, si el body no trae `target` se conserva; `null` o `{}` lo
  quitan.
- `422`: una clave desconocida (`"incluye claves no admitidas: sugar (solo
  kcal, protein, carbs y fat)"`), kcal no entero o fuera de rango, gramos no
  numéricos o fuera de rango, un valor que no es un objeto, o un `target` en
  un bloque de entrenamiento (`"solo se admite en comidas, días y semanas de
  nutrición"`).

**Ejercicios de una sesión** (`exercises`). Una fila por ejercicio; el
**orden del array es el orden** de la sesión (`position` se renumera
0, 1, 2…):
```
{ "exercise_id": "uuid",          (obligatorio; de la biblioteca de la organización, §11)
  "sets": 4,                      (enteros ≥ 0, opcionales: sets, duration_seconds,
  "duration_seconds": 2400,        distance_m, rest_seconds, rounds)
  "distance_m": 15000,
  "rest_seconds": 90,
  "rounds": 3,
  "reps": "8-10",                 (texto, máx. 30)
  "intensity": "70 % 1RM",        (texto, máx. 60)
  "notes": "...",                 (máx. 1000)
  "metrics": { "rir": 2 } }       (métricas propias del deporte, ver abajo)
```
- El ejercicio debe estar en la biblioteca de la organización (global
  publicado o propio); si no, `422`.
- **Métricas por deporte.** Las columnas de la pauta (`sets`, `reps`,
  `duration_seconds`, `distance_m`, `intensity`, `rest_seconds`, `rounds`,
  `notes`) valen para cualquier deporte. Las claves de `metrics` deben ser
  métricas del deporte del bloque (`metrics` de §3 `GET /sports`); un bloque
  sin deporte admite todo el vocabulario (`sets`, `reps`, `weight_kg`, `rir`,
  `rpe`, `rounds`, `work_seconds`, `rest_seconds`, `duration_minutes`,
  `distance_m`, `elevation_gain_m`, `pace`, `heart_rate_zone`,
  `power_watts`). Los valores son números ≥ 0; `pace` y `heart_rate_zone`
  admiten también un texto corto (máx. 20: `"4:30/km"`, `"Z2"`). Ejemplo:
  `metrics: { "rounds": 3 }` en un bloque de `trail` → `422`.
- `session_type` debe ser uno de los `session_types` del deporte (sin
  deporte, cualquiera del vocabulario cerrado). En un bloque de dieta no se
  admite → `422` (`"solo se admite en bloques de entrenamiento"`).
- `exercises` en un bloque de dieta → `422` (`"solo se admiten en una sesión
  de entrenamiento"`).

**Recetas de una comida o un día de nutrición** (`recipes`, NUTRI-047). Una
fila por receta; el **orden del array es el orden** (`position` se renumera
0, 1, 2…). Las comidas de un día salen de agrupar las filas por
`meal_type`:
```
{ "recipe_id": "uuid",            (obligatorio; de la biblioteca de la organización, §11)
  "servings": 1.5,                (> 0 y ≤ 50; si falta, 1)
  "meal_type": "breakfast",       (breakfast | lunch | dinner | snack; obligatorio en un día,
                                   opcional en una comida)
  "time": "08:00",                (opcional, "HH:MM")
  "notes": "..." }                (opcional, máx. 1000)
```
- La receta debe estar en la biblioteca de la organización (global
  publicada o propia); si no, `422` (`"deben estar en la biblioteca de la
  organización (catálogo global publicado o propias)"`). Una receta global
  en borrador tampoco vale.
- Un día con una fila sin `meal_type` → `422` (`"es obligatorio en un día
  de nutrición (desayuno, comida, merienda o cena)"`).
- `recipes` en un bloque de entrenamiento → `422` (`"solo se admiten en una
  comida o un día de nutrición"`). Una semana de nutrición no tiene recetas:
  se compone de días.
- Lista mal formada (`null`, un objeto suelto, entradas sin `recipe_id`) →
  `422` (`"deben ser una lista de objetos con recipe_id"`).

Ejemplo, un día de nutrición con dos recetas en el desayuno:
```
{ "kind": "nutrition_day", "name": "Día tipo 2 400",
  "recipes": [ { "recipe_id": "<avena>",  "servings": 1,   "meal_type": "breakfast", "time": "08:00" },
               { "recipe_id": "<yogur>",  "servings": 1,   "meal_type": "breakfast" },
               { "recipe_id": "<arroz>",  "servings": 1.5, "meal_type": "lunch",     "time": "14:00" } ] }
201:    { ..., "kind": "nutrition_day", "items_count": 3, "length_days": 1,
          "nutrition": { "totals": { "kcal": 1450, ... }, "complete": true, ... },
          "recipes": [ ... ],
          "meals": [ { "meal_type": "breakfast", "time": "08:00", "recipe_row_ids": [ ... ], ... },
                     { "meal_type": "lunch", "time": "14:00", ... } ] }
```

**Huecos de una semana o un programa** (`slots`). Cada uno coloca un bloque
hijo en un día relativo al inicio del padre; dentro del mismo día, el orden
del array es el orden (`position` se renumera 0, 1… por día):
```
{ "child_block_id": "uuid", "day_offset": 2 }
```
Reglas de composición (`422` si no se cumplen):
- **Semana** ← solo sesiones (`training_session`), `day_offset` de 0 a 6.
- **Programa** ← semanas (`training_week`) o programas (`training_program`),
  `day_offset` ≥ 0 y múltiplo de 7 (cada hijo empieza al inicio de una semana
  del programa).
- **Semana de nutrición** ← solo días de nutrición (`nutrition_day`),
  `day_offset` de 0 a 6 y **como mucho un día por `day_offset`** (`"ya tiene
  un día de nutrición en esta semana"`). El mismo día guardado sí puede
  repetirse en varios días de la semana. Una comida (`meal`) como hijo →
  `422`.
- Una sesión, una comida o un día no tienen `slots`, y una semana o un
  programa no tiene `exercises` ni `recipes`.
- El hijo debe ser un bloque de la misma organización.
- **Sin ciclos:** un bloque no puede contenerse a sí mismo ni contener uno
  que ya lo contiene (`"no pueden incluir este mismo bloque ni uno que ya lo
  contenga"`).
- **Profundidad máxima: 4 niveles** contando los bloques que ya lo contienen
  (p. ej. programa → programa → semana → sesión).

Ejemplo, un programa de 4 semanas que repite la misma semana:
```
{ "kind": "training_program", "name": "Bloque 4 semanas",
  "slots": [ { "child_block_id": "<semana>", "day_offset": 0 },
             { "child_block_id": "<semana>", "day_offset": 7 },
             { "child_block_id": "<semana>", "day_offset": 14 },
             { "child_block_id": "<semana>", "day_offset": 21 } ] }
201:    { ..., "kind": "training_program", "items_count": 4, "length_days": 28,
          "slots": [ { "day_offset": 0, "position": 0, "child": { "name": "Semana base", ... } }, ... ] }
```

#### PATCH /organizations/{organization_id}/blocks/{id}
Mismo body que `POST` (sin `kind`); solo cambia lo que se envía.
`exercises`, `recipes` y `slots` **sustituyen** todas las filas: si faltan,
se conservan; `[]` las vacía; un valor mal formado (`null`, un objeto
suelto, entradas sin `exercise_id` / `recipe_id` / `child_block_id`) →
`422`.
```
Body:   { "name": "Pierna v2", "version": 3, "exercises": [ ... ] }
200:    { ...detalle }                  ("version" sube en 1)
403:    sin permiso (assistant sobre un bloque publicado o que pide publicar;
        coach que cambia el status de algo que no creó)
404:    no soy miembro, o el bloque no es de esta organización
409:    { "error": "El bloque ha cambiado desde que lo abriste: recárgalo y vuelve
                    a aplicar tus cambios",
          "current_version": 4 }
422:    validación; también cambiar el kind ("no se puede cambiar: crea un bloque nuevo")
        o una version que no es un número entero
```
- **Versión.** Cada edición correcta suma 1 a `version`. Enviar `version`
  es opcional: si se envía y no coincide con la guardada → `409` con
  `current_version`, y no se guarda nada (bloqueo optimista para que dos
  personas no se pisen). Sin `version`, la edición se aplica siempre.
- Si cambia el `sport` sin enviar `exercises`, se revisan las métricas de
  los ejercicios que ya tiene: si alguna no vale en el deporte nuevo → `422`.
- Todo va en una transacción: con cualquier error no se guarda nada.

#### DELETE /organizations/{organization_id}/blocks/{id}
Necesita `publish_library` (owner: todo; coach: lo que creó). Borra también
sus ejercicios, sus recetas y sus huecos; los bloques hijos y las recetas de
la biblioteca siguen existiendo.
```
204:    sin body
403:    sin permiso
404:    no soy miembro, o el bloque no es de esta organización
422:    lo usa otro bloque ("No se puede borrar: el bloque forma parte de otro bloque"),
        p. ej. un día de nutrición colocado en una semana
```

#### POST /organizations/{organization_id}/blocks/{id}/duplicate
Copia un bloque de la organización, o una plantilla global, como **borrador**: mismo nombre, tipo,
deporte, tipo de sesión, descripción y etiquetas; `created_by_id` = yo,
`copied_from_id` = el original, `source: manual`, `version: 1` (y el mismo
`target`, NUTRI-052). La copia de un bloque propio es
**superficial**: copia los ejercicios de una sesión y las recetas de una
comida o un día (con sus raciones, tipo de comida, hora y notas), pero los
huecos de una semana o un programa siguen apuntando a **los mismos bloques
hijos** (no se copian). La copia de una **plantilla global** (NUTRI-114) es
**completa**: cada bloque hijo distinto se copia también, una sola vez, como
borrador de la organización (con su `copied_from_id`); el resultado no apunta
a ningún bloque global. Sus sesiones pierden la `description`, que en una
plantilla está escrita para el entrenador. Necesita `edit_library` (incluido `assistant`). Sin body.
```
201:    { ...detalle }                  (status draft; el bloque raíz de la copia)
403:    sin permiso
404:    no soy miembro, o el bloque no es de esta organización ni una plantilla publicada
```

#### POST /organizations/{organization_id}/blocks/from_session
Guarda como bloque `training_session` una sesión del plan de un cliente,
para reutilizarla sin teclear sus ejercicios.
```
Body:   { "session_id": "uuid",                 (obligatorio)
          "name": "Fuerza A",                   (obligatorio)
          "description", "tags", "status",      (opcionales)
          "sport": "strength" }                 (opcional)
201:    { ...detalle }                          (source "plan", source_session_id)
403:    sin permiso (assistant que pide status published)
404:    no soy miembro, o la sesión no existe o no es de un cliente a mi alcance
422:    validación (p. ej. un ejercicio de la sesión ya no está en la biblioteca)
```
- **Alcance:** la sesión debe ser de un cliente de esta organización que yo
  puedo ver (`view_clients`: owner todos, coach los suyos, assistant los
  asignados), con el vínculo `active` o `archived` (el histórico de un
  cliente archivado cuenta; una invitación pendiente no).
- `sport`: el enviado o, si falta, el deporte del perfil del cliente.
- `session_type`: el `type` de la sesión si existe en el vocabulario del
  deporte (una sesión `rest` o `mixed` queda sin tipo). `kind` y
  `session_type` del body se ignoran.
- Cada ejercicio de la sesión, en su orden, con `sets`, `reps` y
  `rest_seconds`; su `rpe` pasa a `metrics.rpe` si el deporte admite `rpe`.

#### POST /organizations/{organization_id}/blocks/from_plan_day
Guarda como bloque `nutrition_day` un día del plan de nutrición de un
cliente (NUTRI-047), para reutilizar su "día tipo" sin teclear sus recetas.
```
Body:   { "nutrition_plan_id": "uuid",          (obligatorio)
          "day": 3,                             (obligatorio, de 1 a 7: el day de sus comidas)
          "name": "Día tipo Ana",               (obligatorio)
          "description", "tags", "status",      (opcionales)
          "sport": "trail" }                    (opcional)
201:    { ...detalle }                          (kind nutrition_day, source "plan")
403:    sin permiso (assistant que pide status published)
404:    no soy miembro, o el plan no existe o no es de un cliente a mi alcance
422:    day fuera de 1..7 ("El día del plan debe ser un número entre 1 y 7");
        día sin comidas ("no se pueden tomar de ese día: el día del plan no tiene comidas");
        una receta del día ya no está en la biblioteca; otra validación
```
- **Alcance:** el mismo que `from_session`: el plan debe ser de un cliente
  de esta organización que yo puedo ver (`view_clients`), con el vínculo
  `active` o `archived`; una invitación pendiente no.
- Una fila por comida de ese día, con su receta y:
  - `servings`: las raciones de la comida o, si no tiene, 1;
  - `meal_type`: el tipo de la comida (`breakfast`, `lunch`, `dinner`,
    `snack`);
  - `time`: la hora de esa comida **según el horario del cliente** (sus
    horas de comida o, si no las configuró, las de por defecto).
- Las filas quedan ordenadas por esa hora.
- `sport`: el enviado o, si falta, el deporte del perfil del cliente.
  `kind` y `session_type` del body se ignoran. `source_session_id` queda
  `null`.

#### POST /organizations/{organization_id}/blocks/{id}/scale
Escala las raciones de una **comida** o un **día de nutrición** para
acercar sus kcal a un objetivo (NUTRI-047): p. ej. adaptar un "día tipo" de
2 400 kcal a un cliente de 2 000 kcal en un solo gesto.
```
Body:   { "target_kcal": 2000,              (obligatorio, entero de 100 a 10 000)
          "in_place": false,                (opcional, por defecto false)
          "version": 3 }                    (opcional; solo cuenta con in_place)
201:    { ...detalle }                      (in_place false: copia nueva)
200:    { ...detalle }                      (in_place true: el mismo bloque, version + 1)
403:    sin permiso (assistant que escala in_place un bloque publicado;
        cualquiera que escale in_place una plantilla global)
404:    no soy miembro, o el bloque no es de esta organización ni una plantilla publicada
409:    { "error": "...", "current_version": 4 }   (in_place con una version desfasada)
422:    una semana o un bloque de entrenamiento ("no admite escalado: solo se escala una
        comida o un día de nutrición (los días de una semana se comparten con otros bloques)");
        target_kcal fuera de rango o no entero ("El objetivo de kcal debe ser un número
        entero entre 100 y 10000"); un bloque sin kcal ("no suman kcal: no hay nada que
        escalar"); una ración escalada por encima de 50
```
- **Por defecto crea una copia en borrador** y no toca el original: como
  `duplicate`, con `copied_from_id` = el original y `source: manual`, y de
  nombre `"<nombre> · 2000 kcal"` (recortado para no pasar de 120
  caracteres). Necesita `edit_library`, como crear un borrador (incluido
  `assistant`).
- **`in_place: true`** cambia las raciones del propio bloque y sube su
  `version`; necesita los mismos permisos que editarlo (un `assistant` solo
  sus borradores). Bloqueo optimista con `version` como en `PATCH`.
  Como los días son compartidos, escalar un día en sitio cambia también los
  totales de las semanas de nutrición que lo usan.
- **Cálculo:** factor = objetivo ÷ kcal actuales (sin redondear); cada
  ración × factor se redondea a 0,01 (mínimo 0,01). Los macros escalan con
  las kcal y el total final queda dentro de **±2 %** del objetivo.
- Las semanas no se escalan: sus días son bloques compartidos que pueden
  estar en otras semanas.
- **Objetivo** (`target`, NUTRI-052): el bloque resultante (la copia o el
  propio bloque) queda con `target.kcal` = `target_kcal`. Si el objetivo
  anterior tenía `kcal`, sus objetivos de macros se escalan por el mismo
  factor (objetivo nuevo ÷ kcal del objetivo anterior, con un decimal); si no
  tenía `kcal`, los objetivos de macros se quitan. Un bloque sin objetivo
  pasa a tener `{ "kcal": target_kcal }`. Si un macro escalado pasa de
  1 000 g → `422` del objetivo.

#### GET /organizations/{organization_id}/blocks/{id}/schedule
Calendario expandido: todas las sesiones que programa el bloque, día a día,
recorriendo semanas y programas anidados. Los días sin sesiones no
aparecen. Cualquier miembro. **Solo bloques de entrenamiento**: un bloque
de dieta → `422` (`"El calendario solo está disponible para bloques de
entrenamiento"`).
```
200:    { "block_id": "uuid", "length_days": 28,
          "days": [ { "day_offset": 0,
                      "sessions": [ { "position": 0, "block": { ...resumen de la sesión } } ] },
                    { "day_offset": 2, "sessions": [ ... ] }, ... ] }
404:    no soy miembro, o el bloque no es de esta organización ni una plantilla publicada
422:    el árbol supera los 4 niveles ("El bloque supera el máximo de 4 niveles de
        bloques anidados"); al guardar ya se impide, así que no debería ocurrir
```
- `day_offset` es absoluto desde el inicio del bloque raíz (una sesión en el
  día 2 de la semana colocada en el día 7 sale en el día 9).
- `position` numera las sesiones de un mismo día (0, 1…), en el orden de los
  huecos.
- Ejemplo: 3 sesiones en los días 0, 2 y 4 de una semana, y esa semana en
  los días 0, 7, 14 y 21 de un programa → 12 sesiones en los días 0, 2, 4,
  7, 9, 11, 14, 16, 18, 21, 23 y 25; `length_days: 28`.

---

## 13. Calendario del cliente: aplicar bloques, copiar, mover y deshacer (NUTRI-048)

El entrenador planifica en **fechas reales** del cliente. Las sesiones y
comidas que escribe van a los planes semanales normales del cliente (§4 y
§5), con `origin: "coach"` y el bloque del que salen (`source_block_id`): el
deportista los lee con los mismos endpoints de siempre. Aplicar un bloque es
una **copia**: editar el bloque después no cambia el plan (para eso está
**reaplicar**). Cada operación (aplicar, copiar, mover, reaplicar, borrador
del motor) queda registrada (`CALENDAR_OPERATION`) y la última se puede
**deshacer**. Las ediciones puntuales (cambiar una sesión o una comida,
borrarla) no son operaciones y no se deshacen.

`{client_id}` es el `id` del vínculo `COACH_CLIENT` (el de §10.1), no el del
usuario.

> El calendario del panel web `/admin/panel` (NUTRI-053) usa estos mismos
> servicios directamente, sin pasar por la API: no añade endpoints.

```
GET    /organizations/{organization_id}/clients/{client_id}/calendar                 leer un rango de fechas
POST   /organizations/{organization_id}/clients/{client_id}/calendar/apply           aplicar un bloque
POST   /organizations/{organization_id}/clients/{client_id}/calendar/copy            copiar un rango a otras fechas
POST   /organizations/{organization_id}/clients/{client_id}/calendar/move            mover una sesión o comida
POST   /organizations/{organization_id}/clients/{client_id}/calendar/engine-draft    borrador del motor (una semana)
POST   /organizations/{organization_id}/clients/{client_id}/calendar/undo            deshacer la última operación
GET    /organizations/{organization_id}/clients/{client_id}/calendar/operations      historial de operaciones
POST   /organizations/{organization_id}/clients/{client_id}/calendar/operations/{id}/reapply   reaplicar
PATCH  /organizations/{organization_id}/clients/{client_id}/calendar/sessions/{id}   editar una sesión
PUT    /organizations/{organization_id}/clients/{client_id}/calendar/sessions/{id}/exercises   cambiar sus ejercicios
DELETE /organizations/{organization_id}/clients/{client_id}/calendar/sessions/{id}   borrar una sesión
PATCH  /organizations/{organization_id}/clients/{client_id}/calendar/meals/{id}      editar una comida
DELETE /organizations/{organization_id}/clients/{client_id}/calendar/meals/{id}      borrar una comida
```

**Reglas comunes:**

- **Permisos** (matriz de §9): leer (`GET` del calendario y del historial)
  pide `view_clients` (owner todos, coach los suyos, assistant los
  asignados); escribir (todo lo demás) pide `assign_plans` (owner todos,
  coach los suyos; un assistant nunca escribe → `403`). Organización ajena o
  cliente fuera de alcance → `404`; sin token → `401`.
- El vínculo debe estar **activo**: una invitación pendiente o un cliente
  archivado → `422` `client_not_active` (también al leer).
- Con `engine_plans: true` el motor gestiona los planes del cliente: toda
  escritura (aplicar, copiar, mover, borrador, deshacer, reaplicar y ediciones
  puntuales) → `422` `engine_plans_enabled`; leer sigue funcionando.
- **Errores** `422` con `{ "error": "mensaje", "code": "...", "details": {...} }`
  (`details` solo cuando hay algo que mostrar). Un fallo de validación de una
  columna sigue siendo `422 { "error" }` como en el resto de la API.
- Fechas `YYYY-MM-DD`. Una fecha cae en el plan del cliente (de ese tipo)
  cuya semana la cubre; si no hay, se crea uno en la **rejilla de 7 días**
  anclada en el último plan de ese tipo (si no, en el del otro tipo; si no,
  el lunes ISO de la fecha). Plan nuevo: `origin` de la operación, `week` =
  la mayor del cliente + 1, entreno `status: active`; los objetivos de
  nutrición se copian del último plan de nutrición, o salen del motor para
  su perfil, o quedan a `null`.
- **Lo completado no se toca**: una sesión o comida que el cliente marcó como
  hecha nunca se borra al reemplazar ni al deshacer; se informa en `kept`.
- Las operaciones de un mismo cliente se hacen de una en una (bloqueo sobre
  el vínculo).

**Informe (`report`)** de aplicar, copiar, borrador del motor y reaplicar:

```
{ "conflicts": [ { "date": "2027-01-04",
                   "sessions": [ { "id", "type", "name", "origin", "completed" } ],
                   "meals":    [ { "id", "type", "recipe_id", "origin", "completed" } ] } ],
  "warnings":  [ { "code": "diet_mismatch", "recipe_id", "recipe_name", "diet_prefs": ["vegan"], "message" },
                 { "code": "sport_mismatch", "sport", "client_sport", "message" },
                 { "code": "unfilled_meal", "date", "meal_type", "message" } ],
  "blocked":   [ { "code": "allergen_conflict", "recipe_id", "recipe_name", "allergens": ["gluten"], "message" } ],
  "kept":      [ { "type": "session", "id", "date" } ],
  "counts":    { "sessions", "meals", "plans_created", "sessions_removed", "meals_removed" } }
```

- `conflicts`: lo que ya había en las fechas que se escriben, leído antes de
  escribir (solo fechas con algo). `reapply` no lo devuelve.
- `warnings` no paran nada. `blocked` solo aparece con `dry_run`; sin él, un
  alérgeno es `422`.
- `sport_mismatch` sale cuando el deporte del bloque no es el del cliente ni
  comparte contenido con él (`Sport.content_keys` del deporte del cliente):
  un bloque `strength` en un cliente `gym` **no** avisa (NUTRI-115), uno de
  `trail` en un cliente de pádel sí.
- `"dry_run": true` hace todo y lo deshace: no escribe nada y responde
  `200 { "dry_run": true, "report": {...} }`. Sirve para enseñar los
  conflictos antes de confirmar.
- Sin `dry_run`: `201 { "operation": {...}, "report": {...} }`.

**Operación (`operation`)**, igual en las respuestas y en el historial:

```
{ "id", "kind": "apply", "mode": "replace", "block_id", "reapplied_from_id", "performed_by_id",
  "starts_on", "ends_on", "undone_at", "created_at", "undone": false, "reapplicable": true,
  "options": { ...lo que se pidió },
  "counts": { "sessions", "meals", "plans_created", "sessions_removed", "meals_removed", "moved", "changed" } }
```

`kind` ∈ `apply` | `copy` | `move` | `reapply` | `engine_draft` | `adjustment`
(el ajuste semanal que decide el entrenador desde el panel, NUTRI-061; no se crea
por la API, no es reaplicable y `counts.changed` son las comidas y sesiones cuyos
valores cambió; deshacerlo recupera los valores anteriores, salvo en lo
completado, y la revisión sigue decidida).
`reapplicable` es `true` en un `apply` o `reapply` no deshecho que no tenga
ya un `reapply` no deshecho (solo el último eslabón de la cadena se reaplica;
deshacer ese `reapply` lo vuelve a habilitar).

**Códigos de error (`code`):**

| code | Cuándo |
|---|---|
| `client_not_active` | el vínculo no está activo |
| `engine_plans_enabled` | escritura con `engine_plans: true` (el motor gestiona sus planes) |
| `invalid_dates` | una fecha no es `YYYY-MM-DD` |
| `until_before_start` | la fecha final es anterior a la inicial |
| `span_too_long` | rango demasiado largo (calendario 92 días, aplicar 364, copiar 28) |
| `invalid_weekdays` | `weekdays` fuera de 1–7 |
| `invalid_mode` | `mode` no es `replace` ni `append` |
| `invalid_meal_type` / `meal_type_required` | tipo de comida no válido / un bloque `meal` sin tipo en la fila ni en la petición |
| `allergen_conflict` | una receta tiene alérgenos del cliente (`details.blocked`) |
| `nothing_to_apply` / `nothing_to_copy` / `nothing_to_draft` | no hay nada que escribir |
| `too_deep` | el bloque supera 4 niveles |
| `block_required` | falta `block_id` |
| `nothing_to_undo` | no hay operación que deshacer |
| `not_reapplicable` | no es un `apply`/`reapply`, está deshecha, ya tiene un `reapply` no deshecho, su bloque ya no existe o es una plantilla global retirada |
| `invalid_scope` | `scope` no es `all`, `training` ni `nutrition` |
| `invalid_targets` | `targets` no tiene entre 1 y 12 fechas |
| `invalid_item_type` / `invalid_position` | `type` no es `session`/`meal` / `position` no es un entero ≥ 0 |
| `completed_item` | se intenta mover o borrar algo completado |
| `same_date` | mover a la misma fecha sin cambiar la posición |
| `invalid_sport` | deporte que no existe en el catálogo |
| `invalid_exercises` | `exercises` no es una lista de objetos |
| `exercise_not_available` / `recipe_not_available` | fuera de la biblioteca de la organización |
| `invalid_servings` | raciones ≤ 0 |
| `profile_required` / `unsupported_sport` | el motor no puede proponer (sin perfil / deporte no soportado de un cliente con entrenador) |

Los mensajes salen de i18n (`errors.calendar.*`).

#### GET /organizations/{organization_id}/clients/{client_id}/calendar
Las sesiones y comidas del cliente entre dos fechas, de todos sus planes.
```
Query:  ?from=2027-01-04&to=2027-01-10   (por defecto, la semana ISO actual; máx. 92 días)
200:    { "from": "2027-01-04", "to": "2027-01-10", "undo_available": true,
          "days": [ { "date": "2027-01-04",
                      "sessions": [ { "id", "training_plan_id", "day", "position", "type", "name", "sport",
                                      "notes", "duration_minutes", "origin", "source_block_id",
                                      "calendar_operation_id", "date", "completed",
                                      "exercises": [ { "session_exercise_id", "exercise": {...}, "sets", "reps",
                                                       "rpe", "rest_seconds", "position", "duration_seconds",
                                                       "distance_m", "intensity", "rounds", "notes",
                                                       "metrics" } ] } ],
                      "meals": [ { "id", "nutrition_plan_id", "day", "position", "type", "servings", "notes",
                                   "origin", "source_block_id", "calendar_operation_id", "date", "time",
                                   "completed", "recipe": {...} } ] },
                    ...un elemento por fecha, también las vacías ] }
```
- NUTRI-054: sesiones y comidas llevan `allow_substitutions`; las sesiones,
  además, `skipped` y `feedback` (`{ "rpe", "comment" }` o `null`).
- Las sesiones van por `position`; las comidas por hora (`time` propia o la
  del horario del cliente), luego `position`.
- `undo_available`: hay alguna operación sin deshacer.

#### POST /organizations/{organization_id}/clients/{client_id}/calendar/apply
Aplica un bloque de cualquier tipo (sesión, semana, programa, comida, día o
semana de nutrición) desde `starts_on`. El bloque es de la organización, en
`draft` o `published` (el entrenador que lo aplica es la revisión humana), o
una plantilla global publicada (§12, NUTRI-114), que se aplica sin
duplicarla (sus sesiones quedan sin `notes`: su descripción es para el
entrenador).
```
Body:   { "block_id": "uuid",
          "starts_on": "2027-01-04",
          "until": "2027-02-28",        (opcional, inclusive: repite el bloque cada length_days hasta esa fecha)
          "weekdays": [1, 3, 5],        (opcional, ISO 1 = lunes … 7 = domingo: solo esos días)
          "mode": "replace",            (opcional: replace | append)
          "meal_type": "lunch",         (opcional: tipo de las filas de un bloque meal)
          "dry_run": false }
201:    { "operation": { "kind": "apply", ... }, "report": {...} }
200:    con dry_run
404:    el bloque no es de la organización ni una plantilla global publicada
422:    allergen_conflict, nothing_to_apply, meal_type_required, span_too_long (> 364 días)…
```
- Sin `until` el bloque se pone **una vez**. Con `until` se repite cada
  `length_days` del bloque mientras la repetición empiece antes o en
  `until`; lo que cae después se corta.
- `replace` (por defecto) quita lo que había **solo en las fechas que
  reciben algo**: entreno → las sesiones de esa fecha; día o semana de
  nutrición → las comidas de esa fecha; bloque `meal` → solo las comidas del
  mismo tipo. `append` añade detrás de lo que hay.
- Cada sesión copia el nombre, tipo, deporte, notas y ejercicios con toda su
  pauta del bloque de sesión (`source_block_id` = ese bloque); cada comida,
  receta, raciones, tipo, hora y notas.
- Alérgenos de una receta ∩ alergias del cliente → `422 allergen_conflict`.
  Una receta que no cumple la dieta, o un bloque de otro deporte →
  `warnings`, y se aplica igual.
- Ejemplo: un programa de 8 semanas aplicado el 2027-01-04 crea 8 planes de
  entreno con sus sesiones fechadas en una sola llamada; `undo` los borra.

#### POST /organizations/{organization_id}/clients/{client_id}/calendar/copy
Copia un rango de fechas a otra u otras fechas ("duplicar semana" =
`targets: [from + 7]`). Lo de `from + n` va a `target + n`.
```
Body:   { "from": "2027-01-04", "to": "2027-01-10",       (máx. 28 días)
          "targets": ["2027-01-11", "2027-01-18"],        (1–12 fechas de inicio)
          "scope": "all",                                 (all | training | nutrition)
          "mode": "replace", "dry_run": false }
201:    { "operation": { "kind": "copy", ... }, "report": {...} }
```
- `replace` vacía **todo el rango destino** del alcance (menos lo
  completado), para que sea un espejo del origen; `append` añade.
- Las copias conservan el `origin` y el `source_block_id` de la fila
  original. Origen y destino pueden solaparse.

#### POST /organizations/{organization_id}/clients/{client_id}/calendar/move
Mueve una sesión o comida a otra fecha (puede cambiar de plan) o la reordena
dentro del día.
```
Body:   { "type": "session", "id": "uuid", "to_date": "2027-01-06",
          "position": 0 }                 (opcional: sin ella va al final del día)
201:    { "operation": { "kind": "move", ... },
          "report": { "moved": { "type", "id", "from_date", "to_date", "position" },
                      "counts": { "plans_created" } } }
422:    completed_item, same_date, invalid_position…
```

#### POST /organizations/{organization_id}/clients/{client_id}/calendar/engine-draft
El motor de reglas propone **una semana** desde `starts_on` y se escribe como
operación (`origin: "engine"`), editable y deshacible. Respeta lesiones,
dieta y alergias como un plan generado. No hay paso de "publicar": lo que se
escribe lo ve el cliente.
```
Body:   { "starts_on": "2027-01-04", "scope": "all", "mode": "replace", "dry_run": false }
201:    { "operation": { "kind": "engine_draft", ... }, "report": {...} }
422:    profile_required, unsupported_sport, nothing_to_draft
```
`replace` vacía los 7 días del alcance (menos lo completado). Un hueco de
comida sin receta apta sale en `warnings` (`unfilled_meal`).

#### POST /organizations/{organization_id}/clients/{client_id}/calendar/undo
Deshace la **última operación no deshecha** del cliente. Es una pila: llamar
otra vez deshace la anterior.
```
Body:   {}
200:    { "operation": { ..., "undone": true },
          "report": { "deleted": { "sessions", "meals", "training_plans", "nutrition_plans" },
                      "restored": { "sessions", "meals" }, "moved_back": 0,
                      "kept": [ { "type", "id" } ], "not_restored": [ { "type", "id" } ] } }
422:    nothing_to_undo
```
Borra lo que creó la operación (menos lo completado: `kept`), restaura lo que
quitó **con sus ids originales** (si su plan o receta ya no existe:
`not_restored`), devuelve lo movido a su sitio y borra los planes que creó y
quedaron vacíos. Si una fila creada se editó después, se borra igual.

#### GET /organizations/{organization_id}/clients/{client_id}/calendar/operations
Historial de operaciones, la más reciente primero.
```
Query:  ?limit=20   (por defecto 20, máx. 100)
200:    [ { ...operation } ]
```

#### POST /organizations/{organization_id}/clients/{client_id}/calendar/operations/{id}/reapply
Vuelve a aplicar un `apply` (o `reapply`) con el **contenido actual** del
bloque, en las mismas fechas y opciones. Es la forma explícita de llevar al
plan los cambios de un bloque.
```
Body:   {}
201:    { "operation": { "kind": "reapply", "reapplied_from_id": "uuid", ... },
          "report": { "warnings", "blocked": [], "kept", "counts" } }
404:    la operación no es de este cliente
422:    engine_plans_enabled, not_reapplicable, allergen_conflict, nothing_to_apply
```
Quita las filas de la operación original que siguen existiendo y no están
completadas, y pone las del bloque actual, salvo en una fecha (o fecha y
tipo de comida) donde el cliente ya completó algo de esa operación. Lo que
otras operaciones o ediciones pusieron en esas fechas no se toca. Se puede
deshacer.

#### PATCH /organizations/{organization_id}/clients/{client_id}/calendar/sessions/{id}
Edición puntual de una sesión del cliente. No toca el bloque y la sesión
conserva su `origin` y `source_block_id`. No se deshace con `undo`.
```
Body:   { "name", "type", "duration_minutes", "notes", "sport",      (todos opcionales)
          "allow_substitutions",                                      (NUTRI-054)
          "exercises": [ { "exercise_id", "sets", "reps", "rpe", "rest_seconds", "duration_seconds",
                           "distance_m", "intensity", "rounds", "notes", "metrics": {} } ] }   (opcional)
200:    { ...sesión como en GET calendar }
404:    la sesión no es del cliente
422:    invalid_sport, invalid_exercises, exercise_not_available, validación de columnas
```
`exercises`, si viene, **sustituye la lista entera** en ese orden. Cada
ejercicio debe estar en la biblioteca de la organización (global publicado o
propio). `type` admite los tipos del motor y los `session_types` de
cualquier deporte.

#### PUT /organizations/{organization_id}/clients/{client_id}/calendar/sessions/{id}/exercises
Igual que `PATCH` con solo `exercises`.
```
Body:   { "exercises": [ ... ] }
200:    { ...sesión }
```

#### DELETE /organizations/{organization_id}/clients/{client_id}/calendar/sessions/{id}
#### DELETE /organizations/{organization_id}/clients/{client_id}/calendar/meals/{id}
```
204:    borrada (no se deshace con undo)
422:    completed_item
```

#### PATCH /organizations/{organization_id}/clients/{client_id}/calendar/meals/{id}
Edición puntual de una comida. Mismas reglas que la de una sesión.
```
Body:   { "recipe_id", "servings", "type", "time": "13:30", "notes",
          "allow_substitutions" }                                       (todos opcionales)
200:    { ...comida como en GET calendar, "warnings": [ ... ] }
422:    recipe_not_available, invalid_servings, allergen_conflict, validación de columnas
```
La receta nueva debe estar en la biblioteca de la organización. Si tiene
alérgenos del cliente → `422 allergen_conflict`; si no cumple su dieta, se
guarda con `warnings` (`diet_mismatch`).

---

## 14. Panel del entrenador: inicio y ficha del cliente (retirado en NUTRI-074)

`GET /organizations/{organization_id}/dashboard` y
`GET /organizations/{organization_id}/clients/{id}/overview` (NUTRI-050)
**ya no existen** (sin ruta → `404`). Solo los usaba el panel del entrenador de
la app Expo, que se borró en NUTRI-074. El panel vive en la web `/admin/panel`
(NUTRI-073), que usa los mismos query objects (`CoachDashboardQuery`,
`CoachDashboard::AlertsQuery`, `ClientOverviewQuery`) y las mismas políticas
(`CoachClientPolicy`, `view_clients` y `view_client_data`) sin pasar por la API.

Reglas que siguen vigentes en la web *(defaults provisionales, `AUTOPILOT.md`)*.
"Hoy" es el día en la zona de la aplicación (Madrid):

- **Inicio** (`view_clients`: el `owner` ve todos, el `coach` los suyos y el
  `assistant` los asignados):
  - Las invitaciones pendientes cuentan **también las caducadas**.
  - Check-ins por revisar: de clientes **activos**, de hoy-6 a hoy. Aún no hay
    estado «revisado» (NUTRI-061).
  - Sesiones no hechas: de clientes activos, de hoy-7 a hoy-1, sin marcar como
    hechas; los días de descanso no cuentan. Aún no hay «omitida» (NUTRI-054).
  - Alertas: `no_checkin` (cliente activo desde hace 14 días o más sin
    check-in de hoy-13 a hoy), `injury` (lesión creada desde hoy-6) e
    `invitation_expired` (invitación con `expires_at` pasado).
  - Cada lista, de lo más reciente a lo más antiguo, con **20 como mucho**.
- **Ficha del cliente**: se acota con `view_clients` (fuera de alcance → `404`)
  y se autoriza `view_client_data` (el `assistant`, solo lectura). Solo un
  vínculo **activo** enseña datos; una invitación o un cliente archivado, no.
  Objetivos activos, los **8 últimos** check-ins, el progreso de las **últimas
  12 semanas** y el plan que cubre hoy (si no hay, el último empezado; si
  tampoco, el siguiente).

Cómo se ve cada pantalla: `docs/manual/entrenador/inicio.md` y
`docs/manual/entrenador/clientes.md`.

---

## 15. Mensajes entrenador ↔ cliente (NUTRI-060)

Una conversación 1:1 por vínculo (`COACH_CLIENT`), con mensajes de texto (máx. 2000), una imagen opcional por URL `https` *(provisional: aún no hay servicio de almacenamiento)* y un ancla opcional a una sesión **o** una comida del cliente. Se actualiza por sondeo: el cliente repite `GET …/messages?after=` cada `poll_interval_seconds` (15 s, provisional); Action Cable queda como mejora futura. La conversación se crea al primer uso en un vínculo activo y se queda como histórico al archivarlo (solo lectura).

**Permisos** (`ConversationPolicy`): el cliente lee y escribe en la conversación de su vínculo activo (sin vínculo activo → `404`). Lado entrenador: leer = `view_client_data` (owner todos, coach los suyos, assistant los asignados, también con el vínculo archivado); escribir y marcar leído = `assign_plans` (owner y el coach del cliente; el assistant `403`). Fuera de alcance (otro coach, otra organización, invitación sin cliente) → `404`; vínculo archivado al escribir → `403`.

### Lado del cliente
- `GET /conversation` → conversación (forma abajo).
- `GET /conversation/messages?after=<ISO8601>&limit=` → `{ messages: [Message], unread_count, read_only, poll_interval_seconds }`. Con `after` devuelve los posteriores (más antiguo primero, máx. 100); sin él, los últimos `limit` (50 por defecto, máx. 100), también en orden cronológico. `after` mal formado → `422`.
- `POST /conversation/messages` `{ body, image_url?, session_id?, meal_id? }` (también envuelto en `message`) → `201` `Message`. `422` si el cuerpo está vacío o pasa de 2000, la imagen no es `https`, el ancla no es del cliente o se envían los dos anclajes.
- `PUT /conversation/read` → `{ unread_count: 0, read_at }`; marca leído para el lado del cliente y lee sus avisos `message_new` de la conversación.

### Lado del entrenador
Mismos cuatro endpoints bajo `/organizations/{organization_id}/clients/{client_id}/conversation` (`{client_id}` es el id del `COACH_CLIENT`). El lado entrenador comparte un único «leído» (`coach_read_at`) entre el owner y el coach; el aviso `message_new` va al coach del cliente.

`GET /organizations/{organization_id}/conversations` → bandeja: `{ conversations: [Conversation], unread_count }`, solo las conversaciones con mensajes de los clientes al alcance (`view_client_data`), de la más reciente a la más antigua, con `last_message` y el `unread_count` del lado entrenador.

### Formas
```json
// Conversation
{ "id": "uuid|null", "coach_client_id": "uuid", "status": "active|archived", "read_only": false,
  "coach": { "id": "uuid", "name": "…" }, "client": { "id": "uuid", "name": "…" },
  "last_message_at": "ISO8601|null", "last_message": { "body": "…(140)", "from": "client", "created_at": "…" },
  "unread_count": 2, "poll_interval_seconds": 15 }
// Message
{ "id": "uuid", "conversation_id": "uuid", "from": "coach|client", "mine": true,
  "sender": { "id": "uuid", "name": "…" }, "body": "…", "image_url": null,
  "session_id": "uuid|null", "meal_id": "uuid|null",
  "anchor": { "type": "session|meal", "id": "uuid", "date": "YYYY-MM-DD|null", "title": "…" },
  "created_at": "ISO8601 (µs)" }
```
`last_message` solo aparece en la bandeja (en el resto es `null`). `anchor` es `null` sin ancla o si la sesión/comida se borró después (p. ej. al regenerar el plan; el mensaje se conserva con `session_id`/`meal_id` a `null`). `title` es el nombre de la sesión o de la receta de la comida.

---

## Notas

- **El motor de reglas vive en el backend**, detrás de los endpoints `/generate` y `POST /checkins`. El frontend no calcula nada: pide "genera" o "envío mi check-in" y recibe el resultado. La lógica concreta (fórmulas de calorías/macros, criterios de ajuste) se define en `05-reglas/motor-reglas.md` con el socio experto.
- **Subida de fotos:** en el MVP 1 puede resolverse con una URL ya subida a almacenamiento; el flujo de subida de archivos se detalla al cerrar el stack.
- **Paginación:** los endpoints de listado (`GET /checkins`, `GET /measurements`, etc.) admitirán `?page=` y `?limit=` cuando el historial crezca.
