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

---

## 1. Autenticación y usuario

El token JWT viaja en la cabecera `Authorization` de la respuesta de registro
y login, no en el body.

**Usuario (JSON común a `/auth/*` y `/users/me`).** `role` y `memberships`
llegan con NUTRI-043 (plataforma del entrenador):
```
{ "id", "email", "name",
  "role": "athlete" | "coach",
  "subscription": "free" | "pro" | "elite",
  "memberships": [ { "id", "organization_id", "organization_name",
                     "role": "owner" | "coach" | "assistant" } ],
  "created_at" }
```
`role` es el tipo de cuenta: `athlete` (deportista, por defecto) o `coach`
(cuenta profesional). Los roles dentro de un negocio viven en `memberships`
(ver §9). Un deportista tiene `memberships: []`.

### POST /auth/register
Crea una cuenta. Público.
```
Body:    { "user": { "email": "...", "password": "...", "name": "...",
                     "role": "athlete" | "coach",          (opcional, por defecto athlete)
                     "organization_name": "...",           (opcional, solo con role coach)
                     "invitation_token": "..." } }         (opcional)
201:     { "user": { ...usuario } }        + cabecera Authorization: Bearer <token>
422:     email repetido o inválido, contraseña corta, role distinto de athlete|coach,
         invitation_token desconocido, o invitación no aceptable (ver §9.3)
```
- `role: "coach"` crea, en la misma transacción, una **organización** con el
  usuario como `owner`. Nombre: `organization_name` o, si falta,
  «Organización de <nombre o email>».
- `invitation_token`: el usuario se registra y **acepta la invitación** (mismas
  reglas que `POST /invitations/{token}/accept`). Queda como cuenta `coach`.
- Si algo falla (rol inválido, invitación caducada, email que no coincide…) no
  se crea nada: ni usuario, ni organización, ni membresía.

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
`PUT /profiles/me`.

`sport` (NUTRI-049) debe ser una `key` activa de `GET /sports` (o `null`);
cualquier otro valor → `422`. Se aceptan deportes que el motor aún no
planifica (`engine_supported: false`, p. ej. `boxing` para el cliente de un
entrenador): el perfil se guarda, pero `POST /training-plans/generate`
responde `422`.

### GET /profiles/me
Devuelve el perfil del usuario.
```
200:     { "id", "user_id", ...campos }
```

### PUT /profiles/me
Actualiza el perfil (p. ej. cambia días disponibles o material).
```
Body:    { ...campos a modificar }
200:     { ...profile actualizado }
```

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

> En el MVP 1 los catálogos se gestionan desde el **panel de administración web interno** (Rails), no hay CRUD público en esta API. Los alimentos y las recetas se crean/editan allí. El CRUD público (para el panel de entrenador) llega en MVP 4.

---

## 4. Plan de entrenamiento

### POST /training-plans/generate
Genera el plan de la semana a partir del perfil (llama al motor de reglas).
```
Body:    { "week": 1 }   (opcional; por defecto la siguiente)
201:     { "id", "starts_on", "week", "status",
             "sessions": [ { "id", "day", "type", "duration_minutes",
               "completed", "completed_at",
               "exercises": [ { "session_exercise_id", "exercise": {...},
                                 "sets", "reps", "rpe", "rest_seconds", "position",
                                 "completed", "completed_at" } ] } ] }
```
`completed` (bool) y `completed_at` (ISO 8601 o `null`) en sesiones y ejercicios
salen de los eventos `COMPLETION` del plan (NUTRI-024), cargados en una sola
consulta.

NUTRI-049: si el `sport` del perfil no es `engine_supported` (boxeo,
pádel…), responde `422 { "error": "Todavía no generamos planes de entreno
automáticos para Boxeo. …" }` y no crea nada. El motor solo elige ejercicios
sin deporte, `general` o de un deporte `engine_supported`.

### GET /training-plans
Lista los planes del usuario (historial).
```
200:     [ { "id", "starts_on", "week", "status" } ]
```

### GET /training-plans/{id}
Devuelve un plan completo con sus sesiones y ejercicios (misma forma que
`generate`, con `completed`/`completed_at` en cada sesión y cada ejercicio).
```
200:     { ...plan con sesiones y ejercicios }
```

### POST /session-exercises/{id}/substitute
Sustituye un ejercicio por otro equivalente (respeta material/nivel/lesiones). Sobrescribe la fila y registra un evento `SUBSTITUTION`.
```
Body:    { "exercise_id": "..." (opcional; si falta, el sistema propone uno),
           "reason": "..." (opcional: disliked / no_equipment / injury / no_time / other) }
200:     { ...session_exercise actualizado, "substitution_id": "..." }
```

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
201:     { "id", "starts_on", "week", "target_kcal", "protein", "carbs", "fat",
             "meals": [ { "id", "day", "type", "recipe": {...},
                          "completed", "completed_at" } ],
             "intake_by_day": [ { "day", "consumed": {...}, "target": {...} } ],
             "unfilled_meals": [ { "day", "type" } ] }
```

### GET /nutrition-plans
```
200:     [ { "id", "starts_on", "week", "target_kcal" } ]
```

### GET /nutrition-plans/{id}
Plan completo. Cada comida lleva `completed` (bool) y `completed_at`
(ISO 8601 o `null`); `intake_by_day` resume el consumido frente al objetivo
para **cada día con comidas**, ordenado por día (NUTRI-024). Un día sin nada
marcado devuelve el consumido a cero.
```
200:     { "id", "starts_on", "week", "target_kcal", "protein", "carbs", "fat",
             "meals": [ { "id", "day", "type", "recipe": {...}, "completed", "completed_at" } ],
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
```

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
`PUT /profiles` (solo si ya existe algún plan) encolan el mismo job con un
`reason` distinto: regeneran la **semana activa actual** en el momento
(sin esperar al próximo check-in), no crean una semana nueva. Una lesión
nueva/eliminada solo afecta al `TRAINING_PLAN` (exclusión de grupo
muscular); un cambio de perfil puede afectar a ambos planes. Ninguno de
estos tres endpoints cambia su payload de respuesta por esto.
Con un deporte no `engine_supported` el job regenera la nutrición y omite
el entreno, sin error (NUTRI-049).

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

El resto de celdas de la matriz (biblioteca, planes, IA, datos de clientes)
ya están definidas, pero solo se aplicarán cuando existan sus endpoints.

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
notificaciones). Las invitaciones de **clientes** son otro flujo y aún no
existen.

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
         o ya soy miembro ("Ya eres miembro de esta organización")
```

---

## Notas

- **El motor de reglas vive en el backend**, detrás de los endpoints `/generate` y `POST /checkins`. El frontend no calcula nada: pide "genera" o "envío mi check-in" y recibe el resultado. La lógica concreta (fórmulas de calorías/macros, criterios de ajuste) se define en `05-reglas/motor-reglas.md` con el socio experto.
- **Subida de fotos:** en el MVP 1 puede resolverse con una URL ya subida a almacenamiento; el flujo de subida de archivos se detalla al cerrar el stack.
- **Paginación:** los endpoints de listado (`GET /checkins`, `GET /measurements`, etc.) admitirán `?page=` y `?limit=` cuando el historial crezca.
