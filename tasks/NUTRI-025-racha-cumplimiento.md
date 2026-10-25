# NUTRI-025: Racha y cumplimiento en Progreso

- **Área:** backend+mobile · **Tipo de rama:** `feature`
- **Prioridad:** 🟡 baja-media · **Depende de:** NUTRI-024

## Problema

El diseño de Hoy y Progreso muestra **racha** ("5 días cumpliendo"),
**cumplimiento semanal** y **entrenos hechos**. Ninguno existe: no hay datos de
cumplimiento hasta NUTRI-024 ni cálculo en `GET /progress`.

## Objetivo

Calcular y exponer esas métricas en el backend y pintarlas en la app.

## Alcance

### Dentro
- Definir en la spec qué es "día cumplido" (p. ej. entreno del día hecho, o
  descanso + ≥ N comidas marcadas) — regla **provisional**, documentada en
  `motor-reglas.md` como pendiente de validar con el socio experto.
- Cálculo en un PORO/query object (racha actual, % por semana de las últimas
  8, entrenos hechos) expuesto en `GET /progress`.
- Mobile: bloque racha en Hoy (con días L–D) y bloques de cumplimiento en
  Progreso (NUTRI-017).
- Tests exhaustivos del cálculo (días de descanso, semanas a medias, cambios de plan).

### Fuera
- Gamificación (logros, medallas, notificaciones de racha).

## Criterios de aceptación
- La racha se rompe y reinicia según la regla definida, cubierto con specs.
- Si el usuario no tiene datos, la app no muestra cifras inventadas.

## Referencias
- Canvas de diseño: artboards **Hoy** (Racha) y **Progreso**.
