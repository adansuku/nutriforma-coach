# Contrato de API — MVP 1

Endpoints que conectan la app (frontend) con el servidor (backend). **Stack cerrado:** API REST en **Rails 8 (modo API)** — ver `04-stack/stack-tecnologico.md`. Incorpora las decisiones de `07-decisiones/decisiones-modelado.md` y las señales de microbiota de `06-microbiota/`.

> **Admin:** existe además un **panel de administración web interno** (catálogos, suscripciones, soporte) que no forma parte de esta API pública de la app; se implementa con una solución de admin de Rails sobre los modelos. Ver §Administración en `02-datos/esquema-bd.md`.

## Convenciones

- **Formato:** JSON en peticiones y respuestas.
- **Autenticación:** token JWT en la cabecera `Authorization: Bearer <token>` en todos los endpoints salvo registro y login.
- **Base URL (ejemplo):** `https://api.nutriforma.app/v1`
- **IDs:** `uuid`.
- **Errores:** código HTTP estándar + cuerpo `{ "error": "mensaje" }`.
  - `400` datos inválidos · `401` sin autenticar · `403` sin permiso · `404` no encontrado · `409` conflicto · `422` regla de negocio o validación · `500` error de servidor.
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
  "created_at" }
```
`role` es el tipo de cuenta: `athlete` (deportista, por defecto) o `coach`
(cuenta profesional). Los roles dentro de un negocio viven en `memberships`
(ver §9). Un deportista tiene `memberships: []`.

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
                     "invitation_code": "K7PX9QAM" } }     (opcional, NUTRI-044)
201:     { "user": { ...usuario } }        + cabecera Authorization: Bearer <token>
422:     email repetido o inválido, contraseña corta, role distinto de athlete|coach,
         invitation_token desconocido, o invitación no aceptable (ver §9.3),
         invitation_code desconocido ("El código de invitación no es válido")
         o no aceptable (ver §10)
```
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
conservar siempre un propietario. Cómo traspasar o cerrar la organización lo
decidirá el borrado de cuenta RGPD (NUTRI-034).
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

### GET /users/me
Devuelve el usuario autenticado.
```
200:     { ...usuario }
```

---

## 2. Perfil y formulario inicial

### POST /profiles
Crea el perfil tras el formulario inicial. Uno por usuario.
```
Body:    { "age", "sex", "weight", "height", "body_fat_pct", "goal",
           "sport", "level", "days_per_week", "session_minutes", "equipment",
           "diet_prefs", "allergies" }
201:     { "id", ...profile }
```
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
planifica (`engine_supported: false`, p. ej. `boxing` para el cliente de un
entrenador): el perfil se guarda, pero `POST /training-plans/generate`
responde `422`.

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
generador: un cambio solo de `meal_times` (o una petición sin cambios) no
regenera.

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
contrario).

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
                  "weeks_available" } }
```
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
nunca aparecen en los listados y su `GET /{id}` responde `404`.

### GET /sports
Catálogo de deportes (NUTRI-049): solo los activos, ordenados por
`position`. `name` y las etiquetas de `session_types`/`metrics` salen de
i18n (locale `es`), no de la BD. `engine_supported` indica si el motor del
MVP 1 genera planes de entreno para ese deporte (hoy `trail`, `road`,
`strength`). `icon` es un nombre de glifo de Ionicons.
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
devuelve `[]`. `type` ∈ `strength`, `cardio`, `mobility`, `technique`.
`metrics` (NUTRI-049, array, puede ser `[]`) dice cómo se pauta el
ejercicio (p. ej. boxeo: `rounds`, `work_seconds`, `rest_seconds`) y es
siempre un subconjunto de las `metrics` de su deporte.

### GET /exercises/{id}
```
200:     { ...exercise }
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
200:     { ...recipe, "base_servings",
             "foods": [ { "food": {...}, "quantity_g", "note" } ] }
```

> El catálogo global se gestiona desde el **panel de administración web interno** (Rails), no hay CRUD público de él en esta API. Los entrenadores tienen su propia biblioteca privada con CRUD bajo `/organizations/{organization_id}/library/...` (NUTRI-045, §11).

---

## 4. Plan de entrenamiento

### POST /training-plans/generate
Genera el plan de la semana a partir del perfil (llama al motor de reglas).
```
Body:    { "week": 1 }   (opcional; por defecto la siguiente)
201:     { "id", "starts_on", "ends_on", "week", "status",
             "today_day": 3, "period": "current",
             "days": [ { "day": 1, "date": "2026-12-14", "rest": false, "session_id": "uuid" },
                       { "day": 2, "date": "2026-12-15", "rest": true, "session_id": null },
                       ...7 entradas ],
             "sessions": [ { "id", "day", "date", "type", "duration_minutes",
               "completed", "completed_at",
               "exercises": [ { "session_exercise_id", "exercise": {...},
                                 "sets", "reps", "rpe", "rest_seconds", "position",
                                 "completed", "completed_at" } ] } ] }
```
`completed` (bool) y `completed_at` (ISO 8601 o `null`) en sesiones y ejercicios
salen de los eventos `COMPLETION` del plan (NUTRI-024), cargados en una sola
consulta.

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

NUTRI-049: si el `sport` del perfil no es `engine_supported` (boxeo,
pádel…), responde `422 { "error": "Todavía no generamos planes de entreno
automáticos para Boxeo. …" }` y no crea nada. El motor solo elige ejercicios
sin deporte, `general` o de un deporte `engine_supported`.

NUTRI-044: si el usuario tiene un entrenador activo que no ha activado los
planes automáticos (`coach.engine_plans: false`), responde
`409 { "error": "Tu entrenador se encarga de tus planes. Pídele a él los cambios." }`
y no crea nada. Ver §10.4.

### GET /training-plans
Lista los planes del usuario (historial).
```
200:     [ { "id", "starts_on", "ends_on", "week", "status" } ]
```

### GET /training-plans/{id}
Devuelve un plan completo con sus sesiones y ejercicios (misma forma que
`generate`, con `completed`/`completed_at` en cada sesión y cada ejercicio y
los campos de calendario `today_day`, `period`, `days` y `sessions[].date`).
```
200:     { ...plan con sesiones y ejercicios }
```

### POST /session-exercises/{id}/substitute
Sustituye un ejercicio por otro equivalente (respeta material/nivel/lesiones). Sobrescribe la fila y registra un evento `SUBSTITUTION`.
```
Body:    { "exercise_id": "..." (opcional; si falta, el sistema propone uno),
           "reason": "..." (opcional: disliked / no_equipment / injury / no_time / other) }
200:     { ...session_exercise actualizado, "substitution_id": "..." }
404:     el ejercicio de reemplazo no es del catálogo global publicado
         (borrador, ejercicio privado de una biblioteca o id desconocido)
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
             "meals": [ { "id", "day", "date", "time", "type", "recipe": {...},
                          "completed", "completed_at" } ],
             "intake_by_day": [ { "day", "consumed": {...}, "target": {...} } ],
             "unfilled_meals": [ { "day", "type" } ] }
409:     el entrenador del usuario prepara sus planes (NUTRI-044, ver §10.4)
```

### GET /nutrition-plans
```
200:     [ { "id", "starts_on", "ends_on", "week", "target_kcal" } ]
```

### GET /nutrition-plans/{id}
Plan completo. Cada comida lleva `completed` (bool) y `completed_at`
(ISO 8601 o `null`); `intake_by_day` resume el consumido frente al objetivo
para **cada día con comidas**, ordenado por día (NUTRI-024). Un día sin nada
marcado devuelve el consumido a cero.
```
200:     { "id", "starts_on", "ends_on", "week", "target_kcal", "protein", "carbs", "fat",
             "today_day": 3, "period": "current",
             "days": [ { "day": 1, "date": "2026-12-14" }, ...7 entradas ],
             "meals": [ { "id", "day", "date": "2026-12-16", "time": "08:00", "type",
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
  `time` (`"HH:MM"`, del `meal_times` del dueño del plan; por defecto si no
  tiene perfil). `meals` va ordenado por `day` y luego `time`.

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
             "adjustment": { "delta_kcal", "delta_volume", "notes", "rule" } }
```

### Regeneración fuera del check-in (NUTRI-021)
`POST /profiles/injuries`, `DELETE /profiles/injuries/:id` y
`PUT /profiles` (solo si ya existe algún plan y cambió algún campo que usa el
generador; no por `meal_times` — NUTRI-023) encolan el mismo job con un
`reason` distinto: regeneran la **semana activa actual** en el momento
(sin esperar al próximo check-in), no crean una semana nueva. Una lesión
nueva/eliminada solo afecta al `TRAINING_PLAN` (exclusión de grupo
muscular); un cambio de perfil puede afectar a ambos planes. Ninguno de
estos tres endpoints cambia su payload de respuesta por esto.
Con un deporte no `engine_supported` el job regenera la nutrición y omite
el entreno, sin error (NUTRI-049).
Con un entrenador activo y `engine_plans: false`, el job no hace nada: ni tras
el check-in ni por estos cambios (NUTRI-044, §10.4).

### GET /checkins
Historial de check-ins.
```
200:     [ { ...checkin } ]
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

---

## 8. Exportar a PDF

### GET /training-plans/{id}/pdf
Devuelve el plan de entrenamiento en PDF (o una URL de descarga).

### GET /nutrition-plans/{id}/pdf
Devuelve el plan nutricional en PDF.

---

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
| Ver clientes (`view_clients`, §10) | todos | los suyos | los asignados |
| Invitar clientes (`invite_clients`) | sí | sí | no |
| Planes automáticos, archivar y asistentes de un cliente (`assign_plans`) | todos | los suyos | no |
| Pasar un cliente a otro entrenador (`reassign_clients`) | sí | no | no |
| Crear y editar en la biblioteca (`edit_library`, §11) | sí | sí | solo borradores |
| Publicar y borrar en la biblioteca (`publish_library`, §11) | todo | lo que creó | no |

El resto de celdas de la matriz (planes, IA, datos de clientes) ya están
definidas, pero solo se aplicarán cuando existan sus endpoints.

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
notificaciones). Las invitaciones de **clientes** son otro flujo (§10).

**Invitación (JSON, solo para el owner; incluye el `token`):**
```
{ "id", "organization_id", "email", "role": "coach" | "assistant",
  "status": "pending" | "accepted" | "revoked" | "expired",
  "token", "expires_at", "invited_by_id", "created_at" }
```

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
**Público.** Vista previa para quien tiene el código o el enlace.
```
200:     { "coach_name", "organization_name", "email": "..." | null,
           "status": "invited" | "active" | "archived" | "expired", "expires_at" }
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

### 10.4 Planes de un cliente con entrenador

Mientras el usuario tenga un entrenador activo con `engine_plans: false` (por
defecto), el motor **no genera planes** para él: `POST /training-plans/generate`
y `POST /nutrition-plans/generate` responden `409` y el job semanal
(`RegenerateWeeklyPlansJob`) lo salta. Sus planes anteriores se conservan. Si
el entrenador activa `engine_plans`, todo vuelve a funcionar como para un
deportista sin entrenador. El check-in, las medidas y el progreso no cambian.
Aplicar planes hechos por el entrenador llegará con los tickets de bloques.

---

## 11. Biblioteca del entrenador: ejercicios, recetas y alimentos (NUTRI-045)

Cada organización tiene una **biblioteca privada** de ejercicios, recetas y
alimentos junto al catálogo global. La biblioteca de una organización muestra
el **catálogo global publicado** más **todo lo suyo** (borradores incluidos).
Lo privado no lo ve ninguna otra organización ni ningún deportista: los
generadores, `GET /exercises`, `GET /recipes` y las sustituciones solo leen
el catálogo global (§3, §4, §5).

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
             "metrics", "video_url", "image_url", "image_origin", "image_credit", ...comunes }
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
                (coincidencia exacta)
Recetas:        &tags=vegetarian,gluten_free      (tiene todas)
                &exclude_allergens=gluten,lactosa (ningún alimento con alguno de ellos)
                &kcal_min=300&kcal_max=600        (por ración, inclusivos; también
                                                   protein_, carbs_, fat_ _min/_max)
Alimentos:      &tags=...&exclude_allergens=...
200:     [ { ...item } ]           (un status u origin desconocido devuelve [])
404:     no soy miembro
```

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
                  "metrics": [...], "video_url", "image_url", "image_credit", "status" }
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
422:     se está usando ("No se puede borrar: se está usando en un plan o en una receta"):
         un ejercicio en una sesión, una receta en una comida o un alimento en una receta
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

---

## Notas

- **El motor de reglas vive en el backend**, detrás de los endpoints `/generate` y `POST /checkins`. El frontend no calcula nada: pide "genera" o "envío mi check-in" y recibe el resultado. La lógica concreta (fórmulas de calorías/macros, criterios de ajuste) se define en `05-reglas/motor-reglas.md` con el socio experto.
- **Subida de fotos:** en el MVP 1 puede resolverse con una URL ya subida a almacenamiento; el flujo de subida de archivos se detalla al cerrar el stack.
- **Paginación:** los endpoints de listado (`GET /checkins`, `GET /measurements`, etc.) admitirán `?page=` y `?limit=` cuando el historial crezca.
