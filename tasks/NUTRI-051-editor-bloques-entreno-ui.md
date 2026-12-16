# NUTRI-051: Editor de bloques de entrenamiento en el panel

- **Área:** mobile · **Tipo de rama:** `feature`
- **Prioridad:** 🔴 crítica · **Depende de:** NUTRI-046, NUTRI-050
- **Épica:** [Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) · visión en `docs/11-plataforma-entrenador/vision.md`

## Problema

Los bloques de entrenamiento existen en la API pero no se pueden crear ni editar con comodidad.

## Objetivo

Editor rápido de sesión/semana/programa: añadir desde la biblioteca con búsqueda, reordenar, editar en línea.

## Alcance

### Dentro
- Biblioteca de ejercicios con filtros y búsqueda rápida (teclado en web).
- Editor de sesión: lista ordenable, edición en línea de series/reps/tiempo/descanso/rondas según deporte, duplicar ítem, notas.
- Editor de semana y programa componiendo bloques existentes (añadir un bloque entero de una vez).
- Crear/editar ejercicios propios (con imagen de fallback).
- Atajos y microanimaciones; tests; capturas y manual.

## Criterios de aceptación
- Crear una semana de 4 sesiones a partir de bloques guardados lleva menos de 1 minuto y sin añadir ejercicios uno a uno.
- Tests en verde (RSpec / Jest según área), contrato de API y esquema actualizados, textos vía i18n.
- Capítulo del manual (`docs/manual/`) y capturas actualizados (desde NUTRI-063).
