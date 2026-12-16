# NUTRI-046: Bloques reutilizables de entrenamiento (sesión, semana, programa)

- **Área:** backend · **Tipo de rama:** `feature`
- **Prioridad:** 🔴 crítica · **Depende de:** NUTRI-045, NUTRI-049
- **Épica:** [Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) · visión en `docs/11-plataforma-entrenador/vision.md`

## Problema

Planificar hoy obliga a montar cada sesión ejercicio a ejercicio; no se puede guardar y reutilizar.

## Objetivo

Bloques de entrenamiento guardables y componibles según `docs/11-plataforma-entrenador/vision.md §Modelo de datos`.

## Alcance

### Dentro
- Tabla `blocks` (kind, organización, deporte, nombre, descripción, etiquetas, estado, origen) + `block_exercises` (series, reps/tiempo/distancia, intensidad, descanso, rondas, notas, orden) + `block_slots` para semana/programa.
- Métricas por deporte desde `sports` (p. ej. rondas en boxeo, desnivel en trail, RIR en fuerza).
- API: CRUD, duplicar, versionado simple (updated_at + contador), «guardar como bloque» desde una sesión existente, búsqueda y filtros.
- Validaciones: un programa no puede contenerse a sí mismo; orden estable.
- Specs de modelo, servicio y request.

### Fuera
- Aplicar al calendario (NUTRI-048).
- Editor visual (NUTRI-051).

## Criterios de aceptación
- Se crea un programa de 4 semanas a partir de 3 sesiones guardadas sin repetir ningún ejercicio a mano.
- Tests en verde (RSpec / Jest según área), contrato de API y esquema actualizados, textos vía i18n.
