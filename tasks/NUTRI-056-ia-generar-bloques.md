# NUTRI-056: IA: generar sesiones, días de dieta, semanas y programas

- **Área:** backend+mobile · **Tipo de rama:** `feature`
- **Prioridad:** 🟠 alta · **Depende de:** NUTRI-055, NUTRI-046, NUTRI-047
- **Épica:** [Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) · visión en `docs/11-plataforma-entrenador/vision.md`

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
