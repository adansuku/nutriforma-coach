# Bloques de dieta: el día es un bloque hoja con `block_recipes` y los totales se calculan al leer

**Date**: 2026-12-17

## Context
NUTRI-047 abre los tipos de dieta que ya reservaba la tabla `blocks`
(`meal`, `nutrition_day`, `nutrition_week`; ver
`blocks-single-table-with-slots.md`). Había que decidir dos cosas:

- Cómo se compone un **día de nutrición**: con sus recetas directamente o
  como un compuesto de bloques `meal` (igual que una semana de entrenamiento
  se compone de sesiones).
- Dónde viven los **totales** de kcal y macros (por receta, por comida, por
  día y por semana): guardados en columnas o calculados al leer. Los macros
  por ración de una receta privada de la organización se recalculan desde
  sus alimentos (NUTRI-045) y pueden cambiar después de guardar el bloque.

El caso de uso que manda es guardar el "día tipo" de un cliente y escalarlo
a las kcal de otro en un gesto.

## Decision
- `meal` y `nutrition_day` son **bloques hoja** con filas en
  `block_recipes` (`recipe_id`, `servings`, `meal_type`, `time`, `notes`,
  `position`). En un día, cada fila lleva su `meal_type` (obligatorio) y las
  comidas del día salen de **agrupar las filas por `meal_type`** en el orden
  en que aparece cada tipo. Un bloque `meal` es una comida suelta
  reutilizable; meterla en un día es copiar sus filas (editor, NUTRI-052).
- `nutrition_week` sí es **compuesto**: `block_slots` con hijos
  `nutrition_day` en los días 0–6, como mucho uno por día (composición por
  referencia, como el entrenamiento).
- Los totales **se calculan al leer y nunca se guardan**: el PORO
  `Nutrition::BlockTotals` suma receta × raciones sin redondear y redondea
  al final (kcal entero, gramos a un decimal); `Blocks::NutritionQuery` carga
  en lote las filas y recetas de todos los bloques de una respuesta (tres
  consultas, sin N+1). Lo mismo para `diet_tags` y `allergens`, derivados de
  las recetas.

## Discarded alternative
- **Día como compuesto de bloques `meal`** (`block_slots` día → comida):
  guardar el día de un cliente crearía N bloques `meal` que ensucian la
  biblioteca, editar una comida compartida cambiaría días que no se querían
  tocar, escalar un día obligaría a copiar o tocar comidas compartidas, y
  cada lectura del día añadiría un nivel más de árbol. Los totales por
  comida que daba gratis se obtienen igual agrupando por `meal_type`.
- **Columnas de totales cacheadas** (`blocks.kcal`, `protein`…, o en cada
  `block_recipes`): lecturas más baratas y filtros por kcal en SQL, pero se
  quedan viejas en cuanto cambian los macros de una receta (privada, que se
  recalcula desde sus alimentos, o global editada en el backoffice), y
  mantenerlas al día exigiría invalidar en cascada todos los días y semanas
  que usan esa receta.

## Why
- Un día guardado desde el plan de un cliente es un solo bloque con una fila
  por comida del plan: lo que el entrenador espera ver en la biblioteca.
- Escalar un día (copia en borrador por defecto) solo toca sus propias filas;
  no hay comidas compartidas que proteger. Las semanas no se escalan
  justamente porque sus días sí son compartidos.
- Los totales siempre cuadran con los macros actuales de las recetas, sin
  lógica de invalidación. El coste de cálculo es pequeño (decenas de filas
  por bloque) y la carga en lote lo mantiene en un número fijo de consultas.

## Accepted cost
- No se puede filtrar ni ordenar bloques por kcal en SQL; si hace falta, se
  añadirá una columna derivada con su propia invalidación (aditivo).
- Un bloque `meal` no se reutiliza "por referencia" dentro de un día: si se
  cambia la comida guardada, los días que copiaron sus filas no cambian.
- Cada lectura recalcula: el listado con muchos bloques de dieta depende de
  que `Blocks::NutritionQuery` siga cargando en lote (cubierto con un spec de
  número de consultas).
