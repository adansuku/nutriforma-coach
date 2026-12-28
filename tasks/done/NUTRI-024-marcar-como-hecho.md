# NUTRI-024: Marcar como hecho (entreno, ejercicios y comidas)

- **Área:** backend+mobile · **Tipo de rama:** `feature`
- **Prioridad:** 🟠 media · **Depende de:** NUTRI-023

## Problema

El usuario no puede registrar que ha hecho un ejercicio, un entreno o una
comida. El diseño nuevo se apoya en ese gesto ("Tu día", ejercicios con check,
"Siguiente: Zancada atrás") y además es el dato que hoy falta para:
- pre-rellenar `workouts_done` y el cumplimiento en el check-in (hoy el usuario
  lo estima de memoria),
- calcular racha y cumplimiento semanal (NUTRI-025),
- dar al MVP 3 (IA) una señal de adherencia real.

## Objetivo

Registrar "hecho" en ejercicios, sesiones y comidas del plan, desde la app.

## Alcance

### Dentro
- Modelo de datos **aditivo y reversible** (sin tocar columnas existentes):
  decidir en la spec entre `completed_at` en `session_exercises`/`sessions`/
  `meals` o una tabla de eventos de cumplimiento — recomendado la opción que
  conserve el histórico al regenerar planes.
- Endpoints para marcar/desmarcar (idempotentes), con Pundit.
- Una sesión cuenta como hecha al marcar todos sus ejercicios (o manualmente).
- Mobile: check grande por ejercicio y por comida, botón "Siguiente: …" en el
  entreno, estado en "Tu día". Optimista con rollback si falla.
- **Calorías y macros consumidos del día** (el diseño muestra "1.240 de 2.350
  kcal"): suma de las comidas marcadas como hechas, expuesta por la API junto
  al objetivo del día; la app solo la pinta.
- Pre-rellenar en `GET /checkins/prepare` los entrenos hechos de la semana.
- Actualizar `docs/02-datos/esquema-bd.md` y `docs/03-api/contrato-api.md`.
- Tests: modelo, request specs, policy, pantalla.

### Fuera
- Racha y estadísticas (NUTRI-025).
- Registrar cantidades reales comidas (porciones) — fuera del MVP 1.

## Criterios de aceptación
- Marcar/desmarcar un ejercicio persiste y se ve al reabrir la app.
- El check-in llega con `workouts_done` pre-rellenado a partir de lo marcado.
- Regenerar el plan no borra el histórico de cumplimiento.

## Referencias
- `docs/05-reglas/motor-reglas.md` (uso de cumplimiento en el ajuste).
- Canvas de diseño: artboards **Hoy** y **Entreno de hoy**.
