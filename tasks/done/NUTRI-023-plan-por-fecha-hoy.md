# NUTRI-023: Plan por fecha — "hoy" real y selector de días

- **Área:** backend+mobile · **Tipo de rama:** `feature`
- **Prioridad:** 🔴 alta (sin esto, "Hoy" enseña siempre el día 1)

## Problema

`mobile/src/app/(app)/plan.tsx` toma `training.sessions[0]` como "entreno de
hoy" y filtra comidas con `m.day === 1`. Los planes ya tienen `starts_on`
(`training_plans`, `nutrition_plans`) y `day` en `sessions`/`meals`, pero nadie
traduce "fecha de hoy" → "día del plan". El resultado: el usuario ve el mismo
día toda la semana.

## Objetivo

Que la app muestre el entreno y las comidas del **día real**, y que el usuario
pueda consultar otro día de la semana.

## Alcance

### Dentro
- Definir la regla día del plan ↔ fecha (a partir de `starts_on`; zona horaria
  del usuario) en un único sitio. Decidir en la spec si lo calcula el backend
  (p. ej. exponer `date` por `session`/`meal` o un `today_day` en el plan) o el
  cliente — recomendado backend, para que el cliente no calcule nada del plan.
- Día sin sesión = **día de descanso** explícito.
- **Horario de comidas** (el diseño muestra "Desayuno · 8:00", "Cena · 21:00";
  hoy no existe): hora por defecto por tipo de comida, devuelta por la API y
  editable por el usuario en su perfil (columna/ajuste aditivo). Ordena "Tu día"
  y las comidas.
- Mobile: usar ese dato en Hoy y añadir selector **L–D** en Comida del día.
- Plan caducado (fuera de su semana): estado claro ("Tu semana ha terminado,
  haz el check-in") en lugar de mostrar días viejos.
- Actualizar `docs/03-api/contrato-api.md` si cambia la respuesta.
- Tests: request specs (backend) + tests de pantalla (mobile) con fechas fijas.

### Fuera
- Rediseño visual de Hoy (NUTRI-014) — este ticket solo aporta el dato correcto.

## Criterios de aceptación
- El miércoles la app muestra el día del plan que corresponde al miércoles.
- Un día sin sesión se muestra como descanso, no vacío.
- Cambiar de día en el selector muestra las comidas de ese día.

## Referencias
- `db/schema.rb`: `training_plans.starts_on`, `nutrition_plans.starts_on`, `sessions.day`, `meals.day`.
