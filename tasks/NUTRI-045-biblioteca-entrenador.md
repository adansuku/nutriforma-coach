# NUTRI-045: Biblioteca privada del entrenador (ejercicios, recetas, alimentos)

- **Área:** backend · **Tipo de rama:** `feature`
- **Prioridad:** 🔴 crítica · **Depende de:** NUTRI-043
- **Épica:** [Plataforma del entrenador](epics/mvp4-plataforma-entrenador.md) · visión en `docs/11-plataforma-entrenador/vision.md`

## Problema

Todo el catálogo es global y solo lo edita el staff. Un entrenador necesita sus propios ejercicios y recetas.

## Objetivo

Contenido privado por organización sobre las mismas tablas (`docs/11-plataforma-entrenador/vision.md §Modelo de datos`).

## Alcance

### Dentro
- `organization_id` nullable en `exercises`, `recipes`, `foods` (NULL = global).
- CRUD en API para owner/coach (assistant: solo borradores), con búsqueda y filtros (deporte, grupo muscular, material, nivel, etiquetas, alérgenos, rango de macros) y favoritos.
- Macros de receta calculados en backend desde sus alimentos (reutilizar el cálculo existente).
- Duplicar un ítem global a la biblioteca propia para personalizarlo.
- El generador del atleta en solitario sigue usando solo el global publicado (test de regresión).
- Specs de scopes: una organización nunca ve el contenido privado de otra.

### Fuera
- UI (NUTRI-050+).

## Criterios de aceptación
- Un coach crea una receta privada; otro coach de otra organización no la ve; el generador no la usa para atletas sin entrenador.
- Tests en verde (RSpec / Jest según área), contrato de API y esquema actualizados, textos vía i18n.
