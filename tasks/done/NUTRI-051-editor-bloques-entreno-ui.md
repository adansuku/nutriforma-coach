# NUTRI-051: Editor de bloques de entrenamiento en el panel web

- **Área:** backend (backoffice) · **Tipo de rama:** `feature`
- **Prioridad:** 🔴 crítica · **Depende de:** NUTRI-046, NUTRI-073
- **Épica:** [Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) · visión en `docs/11-plataforma-entrenador/vision.md`

> **Cambio del 2026-12-17 (decisión del propietario):** el panel del entrenador vive en el
> backoffice web **`/admin`** (ERB + Hotwire, NUTRI-073), no en la app Expo. Todo lo que
> este ticket diga «en el panel» se construye ahí, con escritorio primero y adaptado a
> móvil. La app es solo del deportista. Ver `vision.md` § Dónde vive cada interfaz.

## Problema

Los bloques de entrenamiento existen en la API pero no se pueden crear ni editar con comodidad.

## Objetivo

Editor rápido de sesión/semana/programa: añadir desde la biblioteca con búsqueda, reordenar, editar en línea.

## Alcance

### Dentro
- Biblioteca de ejercicios con filtros y búsqueda rápida (atajos de teclado).
- Editor de sesión: lista ordenable, edición en línea de series/reps/tiempo/descanso/rondas según deporte, duplicar ítem, notas.
- Editor de semana y programa componiendo bloques existentes (añadir un bloque entero de una vez).
- Crear/editar ejercicios propios (con imagen de fallback).
- Atajos y microanimaciones; tests; capturas y manual.

## Criterios de aceptación
- Crear una semana de 4 sesiones a partir de bloques guardados lleva menos de 1 minuto y sin añadir ejercicios uno a uno.
- Tests en verde (request specs en RSpec; la interacción con JS se cubre con Playwright en NUTRI-066), contrato de API y esquema actualizados, textos vía i18n.
- Capítulo del manual (`docs/manual/`) y capturas actualizados (desde NUTRI-063).
