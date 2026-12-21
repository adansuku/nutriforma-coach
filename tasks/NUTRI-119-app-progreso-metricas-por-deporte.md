# NUTRI-119: App — Progreso con métricas propias de cada deporte

- **Área:** backend + mobile · **Tipo de rama:** `feat`
- **Prioridad:** 🟡 baja · **Depende de:** NUTRI-112
- **Origen:** auditoría de diseño de la app (NUTRI-110), hallazgo C18, resuelto
  solo en parte en NUTRI-112.

## Problema

Progreso es igual para todos los deportes: la única cifra destacada es el peso.
NUTRI-112 añadió las sesiones hechas con el nombre del deporte, que es lo único
que la API ya devuelve (`compliance.workouts_done`). Faltan las métricas que
cada deporte mira de verdad: carga o volumen en gimnasio, partidos en pádel,
horas y desnivel en trail, kilómetros en running.

## Alcance

### Dentro
- Backend: `/progress` devuelve, por semana, los agregados de las sesiones
  hechas a partir de su pauta (`distance_m`, `duration_seconds`, desnivel,
  peso × series × repeticiones, tipo `match`), según las métricas del deporte
  (`Sport::METRICS`). Contrato en `docs/03-api/` y tests de RSpec.
- App: una `MetricTile` por métrica del deporte en Progreso y su gráfica
  legible (mismo patrón que NUTRI-112), con textos vía i18n.

### Fuera
- Métricas registradas por el deportista fuera del plan (relojes, Strava).

## Criterios de aceptación
- Una clienta de gimnasio, una de pádel y una de trail de la demo ven cifras
  distintas y propias en Progreso, con capturas.
- RSpec, typecheck, lint, Jest y export web en verde.
