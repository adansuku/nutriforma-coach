# NUTRI-042: Perfil — objetivo secundario / prueba física específica

- **Área:** backend+mobile · **Tipo de rama:** `feature`
- **Prioridad:** 🟡 baja

## Problema

`PERFIL` solo contempla `goal`/`sport` genéricos (perder grasa, fuerza,
rendimiento / trail, road...). No captura un objetivo secundario concreto con
métrica propia — por ejemplo, preparar una prueba física de oposición con
baremos numéricos (press banca 30", dominadas 30", trepa de cuerda, velocidad
60m, fondo 1500m). Es justo lo que el socio experto sí recoge hoy a mano (ver
ejemplo real referenciado en `docs/05-reglas/motor-reglas.md §4.5`).

## Objetivo

Capturar un objetivo secundario en texto libre (o estructurado mínimo) en el
perfil, sin implicar baremos automáticos ni lógica de entrenamiento
específica por oposición en el MVP 1.

## Alcance

### Dentro
- Backend: columna nueva en `profiles` (p. ej. `secondary_goal`, texto libre)
  — migración aditiva.
- Mobile: campo opcional en onboarding/editar perfil.
- Visible en el admin junto al resto del perfil, para que quien ajuste un
  plan manualmente tenga el contexto.

### Fuera
- Baremos automáticos, plantillas de entrenamiento específicas por prueba
  física, o lógica del motor de reglas condicionada a este campo — decisión
  de producto aparte, posiblemente ligada a NUTRI-012/013 (objetivo con
  fecha) si se decide modelarlo como un tipo de meta más.

## Criterios de aceptación
- El usuario puede indicar un objetivo secundario en texto libre, opcional.
- Visible en el admin.
- No rompe perfiles existentes (migración aditiva, campo opcional).

## Referencias
- `docs/05-reglas/motor-reglas.md §4.5` — ejemplo real del nivel de detalle
  del socio experto.
- Relacionado con NUTRI-012/013 (objetivo con fecha) si en el futuro se
  decide unificar el modelado de "metas".
