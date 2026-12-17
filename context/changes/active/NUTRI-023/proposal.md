# NUTRI-023: Plan por fecha — "hoy" real, selector de días y horario de comidas

## Story
Como deportista, quiero que "Hoy" me enseñe el entreno y las comidas del día real (y poder mirar otro día), para seguir el plan sin pensar en qué "día del plan" estoy.

## Goal
El backend traduce fecha ↔ día del plan en un único sitio; el cliente solo pinta.

## Context
`plan.tsx` y `nutrition/[id].tsx` calculan el día en cliente (`planDayIndex`, con `% 7`, así que un plan caducado "da la vuelta" y enseña días viejos). No hay horario de comidas ni días de descanso explícitos.

## Scope
### In scope
- Backend PORO `Rules::PlanCalendar` (puro): día N = `starts_on + (N-1)`; semana = `starts_on..starts_on+6`; `today_day` (1–7 o `null`) y `period` (`upcoming` | `current` | `finished`).
- Zona horaria: cabecera `X-Time-Zone` (IANA) en cada petición; inválida/ausente → zona de la app (`Europe/Madrid`). Se usa para "hoy" y para `starts_on` al generar.
- `GET/POST training-plans` (detail): añade `ends_on`, `today_day`, `period`, `date` por sesión y `days[7]` = `{ day, date, rest, session_id }` (descanso explícito).
- `GET/POST nutrition-plans` (detail): añade `ends_on`, `today_day`, `period`, y por comida `date` + `time` ("HH:MM"); comidas ordenadas por `day`, luego `time`.
- Lista (`GET /training-plans`, `/nutrition-plans`): añade `ends_on` (barato, sin N+1).
- Horario de comidas: columna aditiva `profiles.meal_times` (jsonb, default `{}`, solo overrides). Defaults en `Meal::DEFAULT_TIMES` (breakfast 08:00, lunch 14:00, snack 17:30, dinner 21:00 — PROVISIONAL). `ProfileSerializer` devuelve `meal_times` completo (defaults + overrides). `PUT /profiles` acepta `meal_times` parcial; claves fuera de `Meal::TYPES` u horas no `HH:MM` → 422.
- `PUT /profiles` solo encola `RegenerateWeeklyPlansJob` si cambió algún campo de generación (no por `meal_times`).
- Mobile: cliente HTTP envía `X-Time-Zone` del dispositivo; Hoy usa `today_day`/`period`/`days`/`time`; "Tu día" y comidas ordenados por hora con "Desayuno · 8:00"; estado `finished` → tarjeta "Tu semana ha terminado, haz el check-in" (CTA check-in), sin días viejos; `upcoming` → aviso "Tu plan empieza el …".
- Mobile: selector de 7 días (inicial del día de la semana de cada `date`, p. ej. L M X J V S D) en Comida del día; por defecto `today_day` (o día 1). Muestra las comidas del día elegido.
- Mobile: pantalla "Horario de comidas" desde Perfil (4 campos HH:MM) que guarda `meal_times`.
- Docs: `docs/03-api/contrato-api.md`, `docs/02-datos/esquema-bd.md`, manual de usuario (capturas).

### Out of scope
- Rediseño visual de Hoy (NUTRI-014).
- Repartir las sesiones a lo largo de la semana (hoy el builder las pone en días 1..N consecutivos) — se anota como seguimiento.
- `origin` de planes y planes del entrenador (vision.md, otros tickets).
- Notificaciones por hora de comida.

## Closed decisions
- Lo calcula el **backend** (recomendado por el ticket); se elimina `planDayIndex` del cliente.
- Zona horaria por **cabecera** y no columna: sigue al dispositivo (viajes) y no exige migración ni UI.
- `period=finished` no envuelve con `% 7`: `today_day = null`.
- Horas por defecto: horario español (el diseño muestra "Desayuno · 8:00", "Cena · 21:00"); provisional.
- Selector: orden por día del plan (empieza en `starts_on`), etiquetado con el día de la semana real.

## Expected behavior
- Normal: plan con `starts_on` lunes; miércoles → `today_day=3`, Hoy enseña la sesión del día 3 o "Descanso".
- Edge: hoy < `starts_on` → `upcoming`, `today_day=null`. Hoy > `ends_on` → `finished`. Cabecera `X-Time-Zone: Foo/Bar` → zona por defecto, sin error. 23:30 UTC de un martes con `Europe/Madrid` → ya es miércoles.
- Failure: `meal_times: { brunch: "10:00" }` o `{ dinner: "25:00" }` → 422 con mensaje i18n.

## Expected output
JSON ampliado (aditivo, no rompe clientes) + pantallas Hoy/Comida del día/Horario.

## Success criteria
- El miércoles la app muestra el día del plan que corresponde al miércoles.
- Un día sin sesión se muestra como descanso, no vacío.
- Cambiar de día en el selector muestra las comidas de ese día.
- Las comidas aparecen ordenadas por hora con su hora visible.

## Architectural impact
- Affected services: backend, mobile
- Referenced decisions: `pundit-scope-first-then-authorize.md`, `first-sidekiq-job.md`
- Requires a new decision?: yes (fecha del plan calculada en backend con TZ por cabecera)

## Verification without automated tests
### Manual flow
1. `bin/dev up -d`, login, generar plan; `GET /v1/training-plans/:id` con `X-Time-Zone: Europe/Madrid`.
2. En la app: Hoy muestra el día real; Comida del día → tocar otro día.
### What to check
- API: `today_day`, `period`, `days[].rest`, `meals[].time`.
- UI: estado de semana terminada con un plan de `starts_on` antiguo.

## Risks
- Cliente con reloj/zona rara: fallback a zona de la app.
- Regenerar el plan al guardar el horario: mitigado con el filtro de campos de generación.
