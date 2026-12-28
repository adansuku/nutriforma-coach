# NUTRI-117: Cambiar peso u objetivo no recalcula las calorías

- **Área:** backend · **Tipo de rama:** `fix`
- **Prioridad:** 🟠 media

## Contexto

Detectado en la review de NUTRI-040. Desde la segunda semana,
`GenerateNutritionPlan` parte de `target_kcal` del plan anterior
(`context/decisions/incremental-weekly-adjustment.md`). `UpdateProfile` regenera
la semana al cambiar el peso o el objetivo, pero las calorías siguen siendo las
de antes: solo cambian los macros que se derivan de ellas.

## Objetivo

Que un cambio de perfil que altera el gasto o el objetivo recalcule las calorías
desde el perfil, sin perder el ajuste incremental del check-in.

## Criterios de aceptación
- Test de regresión: con un plan previo, cambiar el objetivo cambia las calorías.
- El check-in sigue aplicando su ajuste sobre la semana anterior.
