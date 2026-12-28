# Día del plan calculado en mobile (hasta NUTRI-023)

**Date**: 2026-10-25

> **Superseded by NUTRI-023** (2026-12-17): el backend calcula el día del plan
> con `Rules::PlanCalendar` y la zona de `X-Time-Zone`; `planDayIndex` se ha
> borrado. Ver `../plan-calendar-in-backend-tz-header.md`.

## Decision
La app calcula el día del plan con `planDayIndex(starts_on, today)`:
`((today - starts_on) mod 7) + 1`, sesión = la que tenga ese `day`, sin sesión =
descanso. Vale para entrenamiento y nutrición porque ambos planes exponen
`starts_on` (la fecha de generación) y numeran los días 1–7 desde ella.

## Discarded alternative
Que el backend devuelva `current_day` / `today_session` dentro del plan. Es lo
correcto y es lo que debe hacer NUTRI-023, pero exige cambiar el contrato y el
generador; NUTRI-014 podía resolverse con datos que ya existen.

## Why
Sin esto, la pantalla mostraba siempre `sessions[0]` («día 1») y el AC pide el
día real. El cálculo es de tres líneas y se prueba sin render.

## Accepted cost
La lógica del calendario queda duplicada y depende del reloj/zona del móvil. Si
NUTRI-023 no la sustituye, un plan generado hace días y una app con la fecha mal
enseñan el día equivocado. El helper está aislado en
`mobile/src/features/hoy/hoy.ts` para que 023 lo borre sin tocar la pantalla.
