# Totales en vivo del editor de dieta: vista previa en el servidor

**Date**: 2026-12-17

## Context
El editor de dieta del panel (NUTRI-052) enseña totales de kcal y macros por
receta, franja, día y semana mientras se edita, antes de guardar. El ticket
exige que los calcule el backend, y tienen que cuadrar con los de la API
(`Blocks::NutritionQuery`, decisión `nutrition-blocks-leaf-days-totals-on-read`).

## Decision
`POST /admin/panel/blocks/nutrition_preview` recibe el mismo formulario que se
guarda y responde un Turbo Stream con los paneles de totales. El controlador
Stimulus `nutrition_preview` lo envía 300 ms después de cada cambio (descarta
respuestas viejas). El cálculo es `Blocks::DraftNutrition`, que usa la misma
conversión de fila que `NutritionQuery` (`Nutrition::BlockTotals.row`); la
primera pintura del editor sale de `DraftNutrition.for_block`, por el mismo
camino. En JavaScript no hay ninguna cuenta de macros.

## Discarded alternative
- **Calcular en el navegador** con los macros por ración incrustados en cada
  fila: sin peticiones, pero duplica la lógica de redondeo y agregación en JS
  y puede no cuadrar con la API (justo lo que pide el criterio de aceptación).

## Why
Una sola implementación de los totales; el criterio «los totales coinciden con
los del backend» se cumple por construcción y se prueba con un request spec.

## Accepted cost
- Una petición por ráfaga de cambios (sin escrituras, 1 consulta en
  comida/día y 3 en semana).
- `DraftNutrition` solo cuenta recetas que hoy se podrían guardar: una
  receta global despublicada después de guardar el día sale sin kcal en el
  editor, aunque la API la siga sumando (caso borde aceptado).
