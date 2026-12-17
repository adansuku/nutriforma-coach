# La biblioteca privada vive en las tablas de catálogo con `organization_id` nullable

**Date**: 2026-12-17

## Decision
Los ejercicios, recetas y alimentos privados de una organización (NUTRI-045)
son filas de las mismas tablas `exercises`, `recipes` y `foods`, con
`organization_id` nullable: `NULL` es el catálogo global del staff; con valor,
el elemento es de esa organización. Se añaden `created_by_id` (quién lo creó,
para `publish_library`) y `copied_from_id` (origen de un duplicado, sin FK).
`Catalogable` expone dos scopes: `global` y `library_for(org)` (global
publicado ∪ todo lo de la organización).

## Discarded alternative
- **Tablas separadas por organización** (`organization_exercises`,
  `organization_recipes`, `organization_foods`): duplicaría modelos,
  validaciones, imágenes y serializers, y las recetas privadas tendrían que
  referenciar alimentos de dos tablas (globales y propios). Los planes y los
  futuros bloques tendrían que apuntar a dos tipos de ejercicio y de receta.
- **Copiar el catálogo global entero a cada organización**: miles de filas por
  organización, y una corrección o una foto nueva del catálogo global no
  llegaría a las copias sin un proceso de sincronización.

## Why
- Un solo modelo por tipo: `recipe_foods`, `session_exercises`, `meals` y los
  bloques referencian igual un elemento global o uno privado.
- Mismas validaciones, imágenes (`CatalogImage`) y trazabilidad IA para los
  dos orígenes.
- Lo que la visión ya decía (`docs/11-plataforma-entrenador/vision.md`
  §Modelo de datos) y es una migración aditiva: todas las filas existentes
  quedan globales.
- Duplicar desde el global es copiar una fila y apuntar a ella con
  `copied_from_id`.

## Accepted cost
- **Toda lectura del catálogo de cara al deportista debe acordarse de
  `global`**: generadores, `GET /v1/exercises`, `GET /v1/recipes`,
  sustituciones, backoffice y `catalog.rake`. Un `Exercise.published` sin
  `global` filtraría contenido privado de un entrenador a cualquier
  deportista. Lo protegen specs de regresión (`library_isolation_*`, sobre
  los dos generadores, la API `/v1`, las sustituciones y el backoffice); todo
  código nuevo que lea el catálogo debe partir de `global` o de
  `library_for(org)`.
- Los nombres ya no son únicos en la práctica: un elemento privado puede
  llamarse igual que uno global (por eso `catalog.rake` busca solo en
  `global`).
- Las recetas privadas calculan sus macros desde sus alimentos
  (`Nutrition::RecipeMacros`) y las globales los mantienen a mano: dos
  orígenes de macros en la misma columna.
