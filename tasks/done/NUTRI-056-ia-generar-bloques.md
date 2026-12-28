# NUTRI-056: IA: generar sesiones, días de dieta, semanas y programas

- **Área:** backend (+ backoffice) · **Tipo de rama:** `feature`
- **Prioridad:** 🟠 alta · **Depende de:** NUTRI-055, NUTRI-046, NUTRI-047, NUTRI-073
- **Épica:** [Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) · visión en `docs/11-plataforma-entrenador/vision.md`

> **Cambio del 2026-12-17 (decisión del propietario):** el panel del entrenador vive en el
> backoffice web **`/admin`** (ERB + Hotwire, NUTRI-073), no en la app Expo. Todo lo que
> este ticket diga «en el panel» se construye ahí, con escritorio primero y adaptado a
> móvil. La app es solo del deportista. Ver `vision.md` § Dónde vive cada interfaz.

## Problema

El entrenador quiere pedir «programa de 8 semanas de trail para 50 km, 4 días» y obtener un borrador editable.

## Objetivo

Generación de bloques completos que usan la biblioteca existente (y crean ítems nuevos en borrador solo si faltan).

## Alcance

### Dentro
- Brief de bloque (deporte, objetivo, duración, días/semana, nivel, material, lesiones, dieta, kcal objetivo, cliente opcional).
- La IA elige ejercicios/recetas existentes por id; los que propone nuevos entran como borrador.
- Validación posterior con las reglas del motor (volumen, lesiones R11, alérgenos, kcal) antes de guardar.
- UI: generar, revisar diferencias, editar en el editor de bloques, guardar.
- Tests con el cliente falso.

## Criterios de aceptación
- Un brief de 4 semanas produce un `training_program` borrador válido que se abre en el editor.
- Tests en verde (RSpec / Jest según área), contrato de API y esquema actualizados, textos vía i18n.
- Capítulo del manual (`docs/manual/`) y capturas actualizados (desde NUTRI-063).
